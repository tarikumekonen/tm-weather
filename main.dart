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
  bool _am = false;

  String t(String en, String am) => _am ? am : en;

  String _advice(num rain, num high, num low) {
    if (rain >= 50) return t('Rain likely, take an umbrella.', 'ዝናብ ሊኖር ስለሚችል ጃንጥላ ይያዙ።');
    if (high >= 28) return t('Hot day, drink water.', 'ሙቀት ስለሚኖር ውሃ ይጠጡ።');
    if (low <= 10) return t('It gets cold, carry warm clothes.', 'ቅዝቃዜ ስለሚኖር ሙቅ ልብስ ይያዙ።');
    return t('Have a good day.', 'መልካም ቀን ይሁንልዎ።');
  }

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
        _error = 'city';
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
      _error = 'net';
    }
    if (mounted) setState(() => _busy = false);
  }

  String _sky(int code) {
    if (code == 0) return '☀️ ${t('Clear', 'ጥርት ያለ')}';
    if (code <= 3) return '⛅ ${t('Cloudy', 'ደመናማ')}';
    if (code <= 48) return '🌫️ ${t('Fog', 'ጭጋጋማ')}';
    if (code <= 67 || (code >= 80 && code <= 82)) return '🌧️ ${t('Rain', 'ዝናብ')}';
    if (code <= 86) return '❄️ ${t('Snow', 'በረዶ')}';
    return '⛈️ ${t('Thunderstorm', 'ነጎድጓዳማ ዝናብ')}';
  }

  @override
  Widget build(BuildContext context) {
    final now = _data?['current'];
    final day = _data?['daily'];
    return Scaffold(
      appBar: AppBar(
        title: Text(t('TM Weather', 'TM የአየር ሁኔታ')),
        actions: [
          TextButton(
            onPressed: () => setState(() => _am = !_am),
            child: Text(_am ? 'English' : 'አማርኛ'),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        SvgPicture.asset('assets/logo.svg', height: 100),
        TextField(
          controller: _city,
          onSubmitted: (_) => _load(),
          decoration: InputDecoration(
              labelText: t('City', 'ከተማ'),
              suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _load)),
        ),
        const SizedBox(height: 20),
        if (_busy) const Center(child: CircularProgressIndicator()),
        if (_error.isNotEmpty)
          Text(
              _error == 'city'
                  ? t('City not found', 'ከተማው አልተገኘም')
                  : t('Could not load weather. Check your internet.',
                      'የአየር ሁኔታውን መጫን አልተቻለም። ኢንተርኔትዎን ያረጋግጡ።'),
              textAlign: TextAlign.center),
        if (now != null) ...[
          Text(_place, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22)),
          Text('${now['temperature_2m']}°C',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 64)),
          Text(
              '${_sky(now['weather_code'])}\n${t('Humidity', 'እርጥበት')} ${now['relative_humidity_2m']}%  •  ${t('Wind', 'ንፋስ')} ${now['wind_speed_10m']} ${t('km/h', 'ኪ.ሜ/ሰዓት')}',
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                  _advice(day['precipitation_probability_max'][0] ?? 0,
                      day['temperature_2m_max'][0], day['temperature_2m_min'][0]),
                  textAlign: TextAlign.center),
            ),
          ),
          for (var i = 0; i < (day['time'] as List).length; i++)
            ListTile(
              title: Text('${day['time'][i]}'),
              subtitle: Text(
                  '${_sky(day['weather_code'][i])}  •  ${t('Rain chance', 'የዝናብ ዕድል')} ${day['precipitation_probability_max'][i] ?? '-'}%'),
              trailing: Text(
                  '${day['temperature_2m_max'][i]}° / ${day['temperature_2m_min'][i]}°'),
            ),
        ],
        const Text('Weather data by Open-Meteo.com', textAlign: TextAlign.center),
      ]),
    );
  }
}
