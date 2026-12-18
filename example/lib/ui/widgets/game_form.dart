import 'package:example/models/video_game.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

/// Reusable form for creating or editing a [VideoGame] built with `pkg:una`.
/// Used both in the Client UI (for `Repository.setItem`) and inline in the
/// Server-Side Source Viewer (to simulate another client writing directly to
/// the server).
class GameForm extends StatefulWidget {
  const GameForm({
    super.key,
    this.initialGame,
    required this.submitLabel,
    required this.onSubmit,
  });

  final VideoGame? initialGame;
  final String submitLabel;
  final Future<void> Function(VideoGame game) onSubmit;

  @override
  State<GameForm> createState() => _GameFormState();
}

class _GameFormState extends State<GameForm> {
  late final TextEditingController _titleController;
  late final TextEditingController _studioController;
  late final TextEditingController _yearController;
  late GameGenre _genre;
  late GamePlatform _platform;
  late double _rating;
  String? _titleError;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final g = widget.initialGame;
    _titleController = TextEditingController(text: g?.title ?? '');
    _studioController = TextEditingController(text: g?.studio ?? '');
    _yearController = TextEditingController(
      text: (g?.releaseYear ?? 2025).toString(),
    );
    _genre = g?.genre ?? GameGenre.indie;
    _platform = g?.platform ?? GamePlatform.pc;
    _rating = (g?.rating ?? 90).toDouble();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _studioController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Game title is required');
      return;
    }
    setState(() {
      _titleError = null;
      _submitting = true;
    });
    try {
      final game = VideoGame(
        id: widget.initialGame?.id,
        title: title,
        genre: _genre,
        platform: _platform,
        releaseYear: int.tryParse(_yearController.text.trim()) ?? 2025,
        rating: _rating.round(),
        studio: _studioController.text.trim().isEmpty
            ? 'Indie Studio'
            : _studioController.text.trim(),
        emoji: widget.initialGame?.emoji ?? _genre.emoji,
      );
      await widget.onSubmit(game);
      if (widget.initialGame == null && mounted) {
        _titleController.clear();
        _studioController.clear();
        _yearController.text = '2025';
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    return UnaColumn(
      gap: GapSize.md,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 240,
              child: InputDecorator(
                label: const Text('Game Title *'),
                error: _titleError != null ? Text(_titleError!) : null,
                child: UnaTextField(
                  controller: _titleController,
                  placeholder: const Text('e.g. Hollow Knight: Silksong'),
                  clearable: true,
                  onChanged: (_) {
                    if (_titleError != null) {
                      setState(() => _titleError = null);
                    }
                  },
                ),
              ),
            ),
            SizedBox(
              width: 180,
              child: InputDecorator(
                label: const Text('Studio'),
                child: UnaTextField(
                  controller: _studioController,
                  placeholder: const Text('e.g. Team Cherry'),
                ),
              ),
            ),
            SizedBox(
              width: 100,
              child: InputDecorator(
                label: const Text('Year'),
                child: UnaTextField(
                  controller: _yearController,
                  keyboardType: TextInputType.number,
                  placeholder: const Text('2025'),
                ),
              ),
            ),
            SizedBox(
              width: 165,
              child: InputDecorator(
                label: const Text('Genre'),
                child: UnaSelect<GameGenre>(
                  value: _genre,
                  onChanged: (v) {
                    if (v != null) setState(() => _genre = v);
                  },
                  options: [
                    for (final g in GameGenre.values)
                      UnaSelectOption(
                        value: g,
                        label: '${g.emoji} ${g.label}',
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 165,
              child: InputDecorator(
                label: const Text('Platform'),
                child: UnaSelect<GamePlatform>(
                  value: _platform,
                  onChanged: (v) {
                    if (v != null) setState(() => _platform = v);
                  },
                  options: [
                    for (final p in GamePlatform.values)
                      UnaSelectOption(value: p, label: p.label),
                  ],
                ),
              ),
            ),
          ],
        ),
        UnaRow(
          gap: GapSize.md,
          children: [
            Text(
              'Metascore: ${_rating.round()}',
              style: theme.textTheme.small.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Expanded(
              child: UnaSlider(
                value: _rating,
                min: 50,
                max: 100,
                divisions: 50,
                onChanged: (v) => setState(() => _rating = v),
              ),
            ),
            UnaButton(
              loading: _submitting,
              leading: const PhosphorIcon(PhosphorIconsRegular.plus),
              onPressed: _submit,
              child: Text(widget.submitLabel),
            ),
          ],
        ),
      ],
    );
  }
}
