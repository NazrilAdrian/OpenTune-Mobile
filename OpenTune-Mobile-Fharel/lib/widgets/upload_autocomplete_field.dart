import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'opentune_ui.dart';

class UploadAutocompleteField extends StatefulWidget {
  const UploadAutocompleteField({
    super.key,
    required this.controller,
    this.validator,
    required this.label,
    required this.hint,
    required this.search,
  });

  final TextEditingController controller;
  final String? Function(String?)? validator;
  final String label;
  final String hint;
  final Future<List<String>> Function(String query) search;

  @override
  State<UploadAutocompleteField> createState() =>
      _UploadAutocompleteFieldState();
}

class _UploadAutocompleteFieldState extends State<UploadAutocompleteField> {
  Timer? _debounce;
  List<String> _suggestions = [];
  int _requestId = 0;
  bool _selecting = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant UploadAutocompleteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (_selecting) return;
    final query = widget.controller.text.trim();
    _debounce?.cancel();
    final requestId = ++_requestId;
    if (query.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    setState(() => _suggestions = []);
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      try {
        final results = await widget.search(query);
        if (mounted && requestId == _requestId) {
          setState(() => _suggestions = results);
        }
      } catch (error) {
        debugPrint('Upload field suggestions failed: $error');
      }
    });
  }

  void _select(String value) {
    _requestId++;
    _debounce?.cancel();
    _selecting = true;
    widget.controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    _selecting = false;
    setState(() => _suggestions = []);
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WireframeTextField(
            label: widget.label,
            hint: widget.hint,
            controller: widget.controller,
            validator: widget.validator,
          ),
          if (_suggestions.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: OpenTuneColors.border),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final suggestion in _suggestions)
                    InkWell(
                      onTap: () => _select(suggestion),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        child: Row(
                          children: [
                            const Icon(Icons.person_outline_rounded,
                                size: 18, color: OpenTuneColors.muted),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                suggestion,
                                style: const TextStyle(
                                  color: OpenTuneColors.text,
                                  fontSize: 13,
                                  fontFamily: 'Poppins',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
}
