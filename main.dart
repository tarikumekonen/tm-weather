import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;

void main() => runApp(MaterialApp(
    title: 'TM Weather',
    theme: ThemeData(colorSchemeSeed: Colors.lightBlue, brightness: Brightness.dark),
    home: const Home()));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final _city = TextEditingController(text: 'Addis Ababa');
  Map<String, dynamic>? _data;
  String _place = '';
  String _error = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Map<String, dynamic>> _get(Uri url) async {
    final r = await http.get(url).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw Exception('Server error');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<void> _load() async {
    final name = _city.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = '';
      _data = null;
    });
    try {
      final found = await _get(Uri.https('geocoding-api.open-meteo.com',
          '/v1/search', {'name': name, 'count': '1'}));
      final list = found['results'] as List?;
      if (list == null) {
        _error = 'City not found';
      } else {
        final c = list.first;
        _data = await _get(Uri.https('api.open-meteo.com', '/v1/forecast', {
          'latitude': '${c['latitude']}',
          'longitude': '${c['longitude']}',
          'current': 'temperature_2m,relative_humidity_2m,wind_speed_10m,weather_code',
          'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
          'timezone': 'auto',
        }));
        _place = '${c['name']}, ${c['country'] ?? ''}';
      }
    } catch (_) {
      _error = 'Could not load weather. Check your internet.';
    }
    if (mounted) setState(() => _busy = false);
  }

  String _sky(int code) {
    if (code == 0) return '☀️ Clear';
    if (code <= 3) return '⛅ Cloudy';
    if (code <= 48) return '🌫️ Fog';
    if (code <= 67 || (code >= 80 && code <= 82)) return '🌧️ Rain';
    if (code <= 86) return '❄️ Snow';
    return '⛈️ Thunderstorm';
  }

  @override
  Widget build(BuildContext context) {
    final now = _data?['current'];
    final day = _data?['daily'];
    return Scaffold(
      appBar: AppBar(title: const Text('TM Weather')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        SvgPicture.asset('assets/logo.svg', height: 100),
        TextField(
          controller: _city,
          onSubmitted: (_) => _load(),
          decoration: InputDecoration(
              labelText: 'City',
              suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _load)),
        ),
        const SizedBox(height: 20),
        if (_busy) const Center(child: CircularProgressIndicator()),
        Text(_error, textAlign: TextAlign.center),
        if (now != null) ...[
          Text(_place, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22)),
          Text('${now['temperature_2m']}°C',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 64)),
          Text(
              '${_sky(now['weather_code'])}\nHumidity ${now['relative_humidity_2m']}%  •  Wind ${now['wind_speed_10m']} km/h',
              textAlign: TextAlign.center),
          const SizedBox(height: 20),
          for (var i = 0; i < (day['time'] as List).length; i++)
            ListTile(
              title: Text('${day['time'][i]}'),
              subtitle: Text(
                  '${_sky(day['weather_code'][i])}  •  Rain chance ${day['precipitation_probability_max'][i] ?? '-'}%'),
              trailing: Text(
                  '${day['temperature_2m_max'][i]}° / ${day['temperature_2m_min'][i]}°'),
            ),
        ],
        const Text('Weather data by Open-Meteo.com', textAlign: TextAlign.center),
      ]),
    );
  }
}
