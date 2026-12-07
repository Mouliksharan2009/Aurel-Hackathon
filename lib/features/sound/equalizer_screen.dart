import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/aur_colors.dart';
import '../../app/theme/aur_type.dart';
import '../../core/app_controller.dart';
import '../../core/sound_presets.dart';
import '../../shared/widgets/aur_background.dart';
import '../../shared/widgets/aur_buttons.dart';
import '../../shared/widgets/aur_common.dart';
import '../../shared/widgets/aur_response_curve.dart';

class EqualizerScreen extends StatefulWidget {
  const EqualizerScreen({super.key});

  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  late List<double> _values;
  late String _preset;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final settings = context.read<AppController>().settings;
    _preset = settings.soundProfile;
    _values = List<double>.from(
      settings.soundProfile == 'Custom'
          ? settings.eqBands
          : SoundPresets.forName(settings.soundProfile),
    );
    while (_values.length < 5) {
      _values.add(0);
    }
  }

  void _selectPreset(String name) {
    if (name == 'Custom') return;
    setState(() {
      _preset = name;
      _values = List<double>.from(SoundPresets.values[name]!);
    });
  }

  void _reset() {
    setState(() {
      _preset = 'Balanced';
      _values = [0, 0, 0, 0, 0];
    });
  }

  void _save() {
    final app = context.read<AppController>();
    app.updateSettings(
      app.settings.copyWith(
        soundProfile: _preset == 'Balanced' || _preset == 'Bass' || _preset == 'Vocal'
            ? _preset
            : 'Custom',
        eqBands: _values,
      ),
    );
    showAurToast(context, 'Sound profile saved', icon: Icons.check_rounded);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final aur = context.aur;
    return AurelScaffold(
      child: Column(
        children: [
          AurTopBar(
            showBack: true,
            title: 'Equalizer',
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            actions: [
              AurTextAction(
                label: 'Reset',
                icon: Icons.restart_alt_rounded,
                color: aur.inkMuted,
                onTap: _reset,
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
              physics: const BouncingScrollPhysics(),
              children: [
                Text('FIVE BANDS, AUREL ONLY', style: AurType.label(context, letterSpacing: 1.8)),
                const SizedBox(height: 13),
                Text(
                  'Shape\nthe room.',
                  style: AurType.display(context, size: 44, height: 0.95),
                ),
                const SizedBox(height: 14),
                Text(
                  'This profile is stored for AUREL’s playback. It does not alter Spotify, calls, system audio or your earbuds’ built-in tuning.',
                  style: AurType.sansStyle(context, size: 12, color: aur.inkMuted, height: 1.55),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: SoundPresets.values.keys.where((name) => name != 'Custom').map((name) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: AurPillButton(
                          label: name,
                          isActive: _preset == name,
                          onTap: () => _selectPreset(name),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 18),
                AurCard(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('RESPONSE', style: AurType.label(context, size: 7.3)),
                          const Spacer(),
                          Text(
                            _preset.toUpperCase(),
                            style: AurType.label(context, size: 7.3, color: aur.brass),
                          ),
                          const SizedBox(width: 8),
                          Text('±6 dB', style: AurType.monoStyle(context, size: 8.5, color: aur.inkFaint)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AurResponseCurve(values: _values, height: 130),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: SoundPresets.bands.map((band) {
                          return Text(
                            band,
                            style: AurType.monoStyle(context, size: 8, color: aur.inkFaint),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                AurSectionLabel(label: 'Bands'),
                AurCard(
                  padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
                  child: SizedBox(
                    height: 230,
                    child: Row(
                      children: List.generate(5, (index) {
                        return Expanded(
                          child: Column(
                            children: [
                              Text(
                                _values[index] == 0
                                    ? '0'
                                    : (_values[index] > 0
                                        ? '+${_values[index].toStringAsFixed(1)}'
                                        : _values[index].toStringAsFixed(1)),
                                style: AurType.monoStyle(
                                  context,
                                  size: 9.5,
                                  color: _values[index] == 0 ? aur.inkFaint : aur.brass,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Expanded(
                                child: RotatedBox(
                                  quarterTurns: 3,
                                  child: Slider(
                                    value: _values[index],
                                    min: -6,
                                    max: 6,
                                    divisions: 24,
                                    onChanged: (value) {
                                      setState(() {
                                        _values[index] = value;
                                        _preset = 'Custom';
                                      });
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                SoundPresets.bands[index],
                                style: AurType.monoStyle(context, size: 8.5, color: aur.inkMuted),
                              ),
                              Text(
                                'Hz',
                                style: AurType.sansStyle(context, size: 7.5, color: aur.inkFaint),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const AurInfoNote(
                  text:
                      'Prototype note: this screen stores and previews the profile. A production build would apply it through a tested AudioEffect pipeline and verify behaviour on each Android version and headset.',
                  icon: Icons.science_outlined,
                ),
                const SizedBox(height: 20),
                AurButton(
                  label: 'Save profile',
                  icon: Icons.check_rounded,
                  onTap: _save,
                  expand: true,
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'Speech clarity is kept intact by default',
                    style: AurType.sansStyle(context, size: 9.5, color: aur.inkFaint),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
