import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:launcher_sdk/launcher_sdk.dart';

class WeatherCity {
  const WeatherCity(this.name, this.region, this.lat, this.lon);
  static const tokyo = WeatherCity('Tokyo', 'Japan', 35.68, 139.69);
  final String name, region;
  final double lat, lon;
  factory WeatherCity.fromJson(Map row) {
    final lat = (row['latitude'] as num).toDouble();
    final lon = (row['longitude'] as num).toDouble();
    final name = row['name'] as String;
    if (!lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180 ||
        name.trim().isEmpty)
      throw const FormatException();
    final region = [
      row['admin2'],
      row['admin1'],
      row['country'],
    ].whereType<String>().where((s) => s != name).toSet().join(' · ');
    return WeatherCity(name, region, lat, lon);
  }
  Map<String, Object> toJson() => {
    'name': name,
    'country': region,
    'latitude': lat,
    'longitude': lon,
  };
}

class Conditions {
  const Conditions(this.temperature, this.code, this.day, this.at);
  final double temperature;
  final int code;
  final bool day;
  final DateTime at;
  factory Conditions.fromJson(Map row) => Conditions(
    (row['temperature_2m'] as num).toDouble(),
    row['weather_code'] as int,
    row['is_day'] == 1,
    DateTime.fromMillisecondsSinceEpoch((row['time'] as int) * 1000),
  );
  Map<String, Object> toJson() => {
    'temperature_2m': temperature,
    'weather_code': code,
    'is_day': day ? 1 : 0,
    'time': at.millisecondsSinceEpoch ~/ 1000,
  };
  String get description => switch (code) {
    0 => day ? 'Sunny' : 'Clear',
    1 => 'Mainly clear',
    2 => 'Partly cloudy',
    3 => 'Overcast',
    45 || 48 => 'Fog',
    51 || 53 || 55 => 'Drizzle',
    56 || 57 => 'Freezing drizzle',
    61 => 'Light rain',
    63 => 'Rain',
    65 => 'Heavy rain',
    66 || 67 => 'Freezing rain',
    71 || 73 || 75 || 77 => 'Snow',
    80 || 81 || 82 => 'Showers',
    85 || 86 => 'Snow showers',
    95 => 'Thunderstorm',
    96 || 99 => 'Hailstorm',
    _ => '—',
  };
}

class OpenMeteo {
  Future<Map> _get(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      Future<Map> request() async {
        final res = await (await client.getUrl(uri)).close();
        if (res.statusCode != 200)
          throw HttpException('HTTP ${res.statusCode}');
        return jsonDecode(await res.transform(utf8.decoder).join()) as Map;
      }

      return await request().timeout(const Duration(seconds: 12));
    } finally {
      client.close(force: true);
    }
  }

  Future<List<WeatherCity>> search(
    String query, {
    required String language,
  }) async {
    final json = await _get(
      Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': query.trim(),
        'language': language,
        'count': '8',
      }),
    );
    return (json['results'] as List? ?? const [])
        .cast<Map>()
        .map(WeatherCity.fromJson)
        .toList();
  }

  Future<Conditions> current(WeatherCity city) async {
    final json = await _get(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': city.lat.toString(),
        'longitude': city.lon.toString(),
        'current': 'temperature_2m,weather_code,is_day',
        'timeformat': 'unixtime',
      }),
    );
    return Conditions.fromJson(json['current'] as Map);
  }
}

/// One cache entry per launcher profile. The wallpaper never requests weather.
class WeatherService extends ChangeNotifier {
  static const key = 'folio.weather.v1';
  final api = OpenMeteo();
  final _storage = const LauncherStorage.profile();
  WeatherCity? city;
  bool automatic = true;
  String? locationHint;

  Future<WeatherCity?> _locate(bool ask) async {
    var permission = await Geolocator.checkPermission();
    if (ask && permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      locationHint = permission == LocationPermission.deniedForever
          ? 'Allow location in Settings'
          : 'Enable location';
      return null;
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      locationHint = 'Turn on location';
      return null;
    }
    final fix = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 10),
      ),
    );
    // Open-Meteo only needs a forecast grid, not a precise device fix.
    return WeatherCity(
      'Local',
      '',
      (fix.latitude * 10).round() / 10,
      (fix.longitude * 10).round() / 10,
    );
  }

  Conditions? current;
  bool loading = false, failed = false, _closed = false;
  DateTime? _next;
  Timer? _timer;
  final _viewers = <Object>{};

  // All visible copies share one deadline, including the retry backoff.
  void setVisible(Object card, bool visible) {
    if (_closed) return;
    if (visible) {
      if (_viewers.add(card) && _viewers.length == 1) _schedule();
    } else if (_viewers.remove(card) && _viewers.isEmpty) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (_closed || loading || _viewers.isEmpty) return;
    final delay = _next?.difference(DateTime.now()) ?? Duration.zero;
    _timer = Timer(delay, () => refresh());
  }

  int _generation = 0;
  Future<void>? _restoring;
  Future<void> _writes = Future.value();

  Future<void> _restore() async {
    if (!LauncherHost.available) return;
    try {
      final raw = (await _storage.read(keys: [key])).values[key];
      if (raw is! String || _closed) return;
      final row = jsonDecode(raw) as Map;
      automatic = row['automatic'] == true;
      if (row['city'] != null) city = WeatherCity.fromJson(row['city']);
      if (row['weather'] != null) {
        current = Conditions.fromJson(row['weather']);
        final saved = DateTime.fromMillisecondsSinceEpoch(row['saved']);
        if (!saved.isAfter(DateTime.now()))
          _next = saved.add(const Duration(minutes: 30));
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Weather cache read: ${e.runtimeType}');
    }
  }

  void _persist() {
    if (!LauncherHost.available) return;
    final data = jsonEncode({
      'automatic': automatic,
      'city': city,
      'weather': current,
      'saved': DateTime.now().millisecondsSinceEpoch,
    });
    _writes = _writes.then((_) async {
      try {
        await _storage.writeBatch({key: data});
      } catch (e) {
        debugPrint('Weather cache write: ${e.runtimeType}');
      }
    });
  }

  Future<void> refresh({
    WeatherCity? select,
    bool force = false,
    bool useLocation = false,
  }) async {
    await (_restoring ??= _restore());
    final scheduled = !force && !useLocation && select == null;
    if (_closed || (scheduled && _viewers.isEmpty)) return;
    if (useLocation) {
      if (!automatic) {
        automatic = true;
        city = null;
        current = null;
        _persist();
      }
    } else if (select != null) {
      automatic = false;
      city = select;
      current = null;
      _persist();
    } else if (loading ||
        (!force && (_next?.isAfter(DateTime.now()) ?? false))) {
      _schedule();
      return;
    }
    final ticket = ++_generation;
    loading = true;
    _timer?.cancel();
    _timer = null;
    failed = false;
    locationHint = null;
    notifyListeners();
    try {
      final place = automatic ? await _locate(force || useLocation) : city;
      if (_closed || ticket != _generation) return;
      // Location may finish after the panel closed. Don't start a network
      // request then. An explicit user selection still completes.
      if (scheduled && _viewers.isEmpty) {
        loading = false;
        notifyListeners();
        return;
      }
      if (place == null) throw StateError('Location unavailable');
      final weather = await api.current(place);
      if (_closed || ticket != _generation) return;
      city = place;
      if (_closed || ticket != _generation) return;
      current = weather;
      _next = DateTime.now().add(const Duration(minutes: 30));
      _persist();
    } catch (e) {
      if (_closed || ticket != _generation) return;
      debugPrint('Weather refresh: ${e.runtimeType}');
      failed = true;
      if (automatic && e is TimeoutException && city == null)
        locationHint = 'Request timed out';
      _next = DateTime.now().add(const Duration(minutes: 5));
    }
    if (!_closed && ticket == _generation) {
      loading = false;
      _schedule();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    _viewers.clear();
    super.dispose();
  }
}
