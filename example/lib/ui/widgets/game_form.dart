import 'package:example/models/video_game.dart';
import 'package:flutter/material.dart';

/// Reusable form for creating or editing a [VideoGame]. Used both in the
/// Client UI (for `Repository.setItem`) and inline in the Server-Side Source
/// Viewer (to simulate another client writing directly to the server).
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
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _studioController;
  late final TextEditingController _yearController;
  late GameGenre _genre;
  late GamePlatform _platform;
  late double _rating;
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
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final game = VideoGame(
        id: widget.initialGame?.id,
        title: _titleController.text.trim(),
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
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 240,
                child: TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Game Title *',
                    hintText: 'e.g. Hollow Knight: Silksong',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
              ),
              SizedBox(
                width: 180,
                child: TextFormField(
                  controller: _studioController,
                  decoration: const InputDecoration(
                    labelText: 'Studio',
                    hintText: 'e.g. Team Cherry',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              SizedBox(
                width: 100,
                child: TextFormField(
                  controller: _yearController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Year',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<GameGenre>(
                  isExpanded: true,
                  initialValue: _genre,
                  decoration: const InputDecoration(
                    labelText: 'Genre',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: GameGenre.values
                      .map(
                        (g) => DropdownMenuItem(
                          value: g,
                          child: Text('${g.emoji} ${g.label}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _genre = v);
                  },
                ),
              ),
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<GamePlatform>(
                  isExpanded: true,
                  initialValue: _platform,
                  decoration: const InputDecoration(
                    labelText: 'Platform',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: GamePlatform.values
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(p.label),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _platform = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Metascore: ${_rating.round()}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              Expanded(
                child: Slider(
                  value: _rating,
                  min: 50,
                  max: 100,
                  divisions: 50,
                  label: _rating.round().toString(),
                  onChanged: (v) => setState(() => _rating = v),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_circle_outline, size: 18),
                label: Text(widget.submitLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
