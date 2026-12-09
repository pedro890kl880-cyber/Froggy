import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/settings.dart';
import '../models/weather.dart';
import 'foreground.dart';

class WeatherOverlay extends StatefulWidget {
  const WeatherOverlay({
    super.key,
    required this.weather,
    required this.settings,
  });

  final WeatherData? weather;
  final Settings settings;

  @override
  State<WeatherOverlay> createState() => _WeatherOverlayState();
}

class _WeatherOverlayState extends State<WeatherOverlay>
    with WidgetsBindingObserver, ForegroundAware<WeatherOverlay> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleTick();
  }

  void _scheduleTick() {
    _timer?.cancel();
    _timer = null;
    if (!foreground) return;
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day, now.hour, now.minute)
        .add(const Duration(minutes: 1));
    _timer = Timer(next.difference(now) + const Duration(milliseconds: 50), () {
      if (!mounted) return;
      setState(() {});
      _scheduleTick();
    });
  }

  @override
  void onForegroundChanged(bool foreground) => _scheduleTick();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _time {
    final fmt = widget.settings.hourFormat == ClockFormat.h12
        ? DateFormat.jm()
        : DateFormat.Hm();
    final now = widget.weather?.localTime ?? DateTime.now();
    return fmt.format(now);
  }

  /// Dia da semana abreviado em maiúsculas (SEX, SAT, ...).
  String _dayLabel(DateTime d) => DateFormat.E().format(d).toUpperCase();

  /// Ícone para cada condição. Troca aqui por outros ícones/imagens se quiseres.
  IconData _icon(WeatherCondition c, {bool night = false}) {
    switch (c) {
      case WeatherCondition.sunny:
        return night ? Icons.nightlight_round : Icons.wb_sunny;
      case WeatherCondition.cloudy:
        return Icons.cloud;
      case WeatherCondition.hazy:
        return Icons.blur_on;
      case WeatherCondition.rainy:
        return Icons.water_drop;
      case WeatherCondition.snowy:
        return Icons.ac_unit;
    }
  }

  /// Uma coluna: etiqueta em cima, ícone + temperatura ao lado, em baixo.
  Widget _column({
    required String label,
    required IconData icon,
    required String temp,
    required Color color,
    required double labelSize,
    required double tempSize,
    required List<Shadow>? shadow,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white70,
            fontSize: labelSize,
            fontWeight: FontWeight.w500,
            shadows: shadow,
          ),
        ),
        SizedBox(height: labelSize * 0.3),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: tempSize * 1.1, shadows: shadow),
            SizedBox(width: tempSize * 0.25),
            Text(
              temp,
              style: TextStyle(
                color: color,
                fontSize: tempSize,
                fontWeight: FontWeight.w500,
                shadows: shadow,
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final w = widget.weather;
    final showWeather = s.showWeather && w != null;
    if (!s.showClock && !showWeather) {
      return const SizedBox.shrink();
    }
    final stale = w?.isStale ?? false;
    final tempColor = stale ? Colors.white.withValues(alpha: 0.6) : Colors.white;
    final shadow = s.textShadows;
    final tv =
        MediaQuery.navigationModeOf(context) == NavigationMode.directional;

    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final scale = s.overlayScale;
        final tempBase = (h * 0.075).clamp(16.0, tv ? 22.0 : 30.0);
        final timeSize = (h * 0.16).clamp(28.0, tv ? 46.0 : 72.0) * scale;
        final tempSize = tempBase * scale;
        final labelSize = (tempBase * 0.6).clamp(11.0, 18.0) * scale;
        final pad = (h * 0.06).clamp(16.0, tv ? 22.0 : 32.0);

        final items = <Widget>[];

        // Hora (esquerda).
        if (s.showClock) {
          items.add(
            Text(
              _time,
              style: TextStyle(
                color: Colors.white,
                fontSize: timeSize,
                fontWeight: FontWeight.w300,
                height: 1.0,
                shadows: shadow,
              ),
            ),
          );
        }

        // Colunas: NOW + próximos dias.
        if (showWeather) {
          final night = w.dayPart == DayPart.night;

          items.add(
            _column(
              label: 'NOW',
              icon: _icon(w.condition, night: night),
              temp: s.formatTemp(w.temperatureC),
              color: tempColor,
              labelSize: labelSize,
              tempSize: tempSize,
              shadow: shadow,
            ),
          );

          for (final d in w.forecast) {
            items.add(
              _column(
                label: _dayLabel(d.date),
                icon: _icon(d.condition),
                temp: s.formatTemp(d.tempMaxC),
                color: tempColor,
                labelSize: labelSize,
                tempSize: tempSize,
                shadow: shadow,
              ),
            );
          }
        }

        // Espaço entre os elementos.
        final spaced = <Widget>[];
        for (var i = 0; i < items.length; i++) {
          if (i > 0) spaced.add(SizedBox(width: pad));
          spaced.add(items[i]);
        }

        return SafeArea(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: EdgeInsets.all(pad),
              // FittedBox encolhe tudo se o ecrã for estreito (telemóvel em pé).
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: spaced,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
