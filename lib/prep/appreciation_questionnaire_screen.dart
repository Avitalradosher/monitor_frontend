import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heart_feedback/experiment/experiment_store.dart';
import 'package:heart_feedback/l10n/l10n.dart';
import 'package:heart_feedback/protocols/protocol_round_footer.dart';
import 'package:heart_feedback/shell/research_admin_mode.dart';

import 'questionnaire_body_map.dart';

class AppreciationQuestionnaireScreen extends StatefulWidget {
  const AppreciationQuestionnaireScreen({super.key, required this.phase});

  final String phase;

  @override
  State<AppreciationQuestionnaireScreen> createState() =>
      _AppreciationQuestionnaireScreenState();
}

class _AppreciationQuestionnaireScreenState
    extends State<AppreciationQuestionnaireScreen> {
  final _scrollController = ScrollController();
  Map<String, dynamic>? _questionnaire;
  Map<String, dynamic> _answers = {};
  int _section = 0;
  bool _busy = true;
  bool _hasUnsavedChanges = false;
  late final bool _preview = ResearchAdminMode.instance.isActive;
  String? _missingField;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await ExperimentStore.instance
        .researchQuestionnaire(widget.phase, preview: _preview);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result != null) _apply(result);
    });
  }

  void _apply(Map<String, dynamic> result) {
    _questionnaire = result;
    _hasUnsavedChanges = false;
    _answers =
        _preview ? {} : Map<String, dynamic>.from(result['answers'] as Map);
    _section = _preview ? 0 : result['section_index'] as int;
    _missingField = null;
  }

  bool _matches(Map<String, dynamic> rule) {
    final value = _answers[rule['field']];
    final allowed = rule['values'] as List;
    return value is List
        ? value.any(allowed.contains)
        : allowed.contains(value);
  }

  bool _visible(Map<String, dynamic> field) {
    final condition = field['when'];
    return condition is! Map<String, dynamic> || _matches(condition);
  }

  bool _hasAnswer(Map<String, dynamic> field) {
    final value = _answers[field['key']];
    if (field['type'] == 'body' && value is Map) return value['worst'] != null;
    if (value is String) return value.trim().isNotEmpty;
    if (value is List) return value.isNotEmpty;
    return value != null;
  }

  bool _validateSection(List<Map<String, dynamic>> fields) {
    for (final field in fields.where(_visible)) {
      final kind = field['type'];
      if (kind == 'heading' || kind == 'metadata') continue;
      final condition = field['required_when'];
      final key = field['key'] as String;
      final required = field['optional'] != true ||
          (condition is Map<String, dynamic> && _matches(condition));
      if ((required || (kind == 'body' && _answers[key] != null)) &&
          !_hasAnswer(field)) {
        setState(() => _missingField = key);
        final anchor = _fieldKeys[key]?.currentContext;
        if (anchor != null) {
          Scrollable.ensureVisible(anchor,
              duration: const Duration(milliseconds: 260));
        }
        return false;
      }
    }
    return true;
  }

  final _fieldKeys = <String, GlobalKey>{};

  Future<void> _save(int next, {
    required bool submit,
    bool exitAfterSave = false,
  }) async {
    final current = _questionnaire;
    if (current == null || _busy || _preview) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final result = await ExperimentStore.instance.researchQuestionnaire(
      widget.phase,
      draft: {
        'version': current['version'],
        'section_index': next,
        'answers': _answers,
        'submit': submit,
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result != null) _apply(result);
    });
    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.researchQuestionnaireSaveError)),
      );
    } else if (result['submitted'] == true) {
      Navigator.of(context).pop(true);
    } else if (exitAfterSave) {
      Navigator.of(context).pop(false);
    } else if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _update(String key, Object? value) {
    setState(() {
      if (value == null) {
        _answers.remove(key);
      } else {
        _answers[key] = value;
      }
      _hasUnsavedChanges = true;
      if (_missingField == key) _missingField = null;
    });
  }

  void _choose(Map<String, dynamic> field, int value) {
    final key = field['key'] as String;
    if (field['type'] != 'multi') {
      _update(key, value);
      return;
    }
    final chosen = List<int>.from((_answers[key] as List?) ?? []);
    final exclusive = field['exclusive'];
    if (chosen.contains(value)) {
      chosen.remove(value);
    } else {
      if (value == exclusive) chosen.clear();
      chosen.remove(exclusive);
      chosen.add(value);
    }
    _update(key, chosen.isEmpty ? null : chosen);
  }

  String _text(Map<String, dynamic> data, String key, bool english) =>
      (data[english ? '${key}_en' : key] ?? data[key] ?? '') as String;

  Widget _input(Map<String, dynamic> field, bool english, bool readOnly) {
    final key = field['key'] as String;
    final kind = field['type'];
    final value = _answers[key];
    final enabled = !_busy && !readOnly;
    if (kind == 'metadata') {
      final source = field['source'];
      final data = _questionnaire![source]?.toString() ?? '';
      return SelectableText(
          source == 'recorded_at' ? data.split('T').first : data);
    }
    if (kind == 'body') {
      return QuestionnaireBodyMap(
        value: value as Map<String, dynamic>?,
        enabled: enabled,
        onChanged: (value) => _update(key, value),
      );
    }
    if (kind == 'text' || kind == 'integer') {
      return TextFormField(
        initialValue: value?.toString(),
        enabled: enabled,
        maxLength: kind == 'integer' ? 9 : 1000,
        maxLines: kind == 'integer' ? 1 : 2,
        keyboardType:
            kind == 'integer' ? TextInputType.number : TextInputType.text,
        inputFormatters:
            kind == 'integer' ? [FilteringTextInputFormatter.digitsOnly] : null,
        decoration: const InputDecoration(
            border: OutlineInputBorder(), counterText: ''),
        onChanged: (value) =>
            _update(key, kind == 'integer' ? int.tryParse(value) : value),
      );
    }
    final min = field['min'] as int? ?? 0;
    final max = field['max'] as int? ?? 0;
    if (kind == 'scale' && max > 10) {
      return Row(
        children: [
          Expanded(
            child: Slider(
              value: (value as num?)?.toDouble() ?? min.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max - min,
              label: value?.toString(),
              onChanged:
                  enabled ? (number) => _update(key, number.round()) : null,
            ),
          ),
          if (enabled && value == null)
            TextButton(
              onPressed: () => _update(key, min),
              child: Text('$min%'),
            )
          else
            Text(value == null ? '—' : '$value%'),
        ],
      );
    }
    final labels = kind == 'scale'
        ? [for (var i = min; i <= max; i++) '$i']
        : List<String>.from((english ? field['options_en'] : null) as List? ??
            field['options'] as List);
    return Wrap(
      spacing: 8,
      runSpacing: 5,
      children: [
        for (final (index, label) in labels.indexed)
          ChoiceChip(
            label: Text(label),
            selected:
                value is List ? value.contains(index) : value == index + min,
            onSelected: enabled ? (_) => _choose(field, index + min) : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = widget.phase == 'before'
        ? l10n.appreciationTitleBefore
        : l10n.appreciationTitleAfter;
    final questionnaire = _questionnaire;
    if (questionnaire == null || questionnaire['available'] != true) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: _busy
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(questionnaire == null
                        ? l10n.researchQuestionnaireLoadError
                        : l10n.researchQuestionnaireUnavailable),
                    if (questionnaire == null)
                      TextButton(
                        onPressed: () {
                          setState(() => _busy = true);
                          _load();
                        },
                        child: Text(l10n.tryAgain),
                      ),
                  ],
                ),
        ),
      );
    }
    final sections =
        List<Map<String, dynamic>>.from(questionnaire['sections'] as List);
    final section = sections[_section];
    final fields = List<Map<String, dynamic>>.from(section['fields'] as List)
        .where((field) => field['type'] != 'metadata')
        .toList();
    final last = _section + 1 == sections.length;
    final readOnly = !_preview && questionnaire['submitted'] == true;
    final browseLocally = readOnly || _preview;
    final english = Localizations.localeOf(context).languageCode == 'en';
    final instructions = english
        ? (section['instructions_en'] ?? section['instructions']) as List
        : section['instructions'] as List;
    final saveOnExit = widget.phase == 'after' &&
        !browseLocally &&
        _hasUnsavedChanges;
    return PopScope(
      canPop: !_busy && !saveOnExit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && saveOnExit && !_busy) {
          _save(_section, submit: false, exitAfterSave: true);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Column(
                  children: [
                    Text(l10n.researchQuestionnaireProgress(
                        _section + 1, sections.length)),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                        value: (_section + 1) / sections.length),
                  ],
                ),
              ),
              Expanded(
                child: Directionality(
                  textDirection:
                      english ? TextDirection.ltr : TextDirection.rtl,
                  child: SingleChildScrollView(
                    key: ValueKey(section['id']),
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(_text(section, 'title', english),
                            style: Theme.of(context).textTheme.titleLarge),
                        for (final instruction in instructions)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(instruction as String),
                          ),
                        for (final field in fields.where(_visible))
                          Padding(
                            key: field['key'] == ''
                                ? null
                                : _fieldKeys.putIfAbsent(
                                    field['key'] as String, GlobalKey.new),
                            padding: const EdgeInsets.only(top: 20, bottom: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_text(field, 'label', english),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                if (field['type'] != 'heading') ...[
                                  const SizedBox(height: 8),
                                  if (_text(field, 'caption', english)
                                      .isNotEmpty)
                                    Text(_text(field, 'caption', english)),
                                  _input(field, english, readOnly),
                                  if (_missingField == field['key'])
                                    Text(l10n.researchQuestionnaireRequired,
                                        style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error)),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.phase == 'after' && !browseLocally)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          if (_hasUnsavedChanges) {
                            _save(_section, submit: false, exitAfterSave: true);
                          } else {
                            Navigator.of(context).pop();
                          }
                        },
                  child: Text(l10n.researchQuestionnaireSaveAndExit),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    if (_section > 0)
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () {
                                if (browseLocally) {
                                  setState(() => _section--);
                                  _scrollController.jumpTo(0);
                                } else {
                                  _save(_section - 1, submit: false);
                                }
                              },
                        child: Text(MaterialLocalizations.of(context)
                            .backButtonTooltip),
                      ),
                    Expanded(
                      child: ProtocolPrimaryButton(
                        label: _busy
                            ? l10n.saving
                            : last
                                ? (browseLocally
                                    ? l10n.finish
                                    : l10n.researchQuestionnaireSubmit)
                                : l10n.nextAction,
                        onPressed: _busy
                            ? null
                            : () {
                                if (browseLocally) {
                                  if (last) {
                                    Navigator.of(context).pop(readOnly);
                                  } else {
                                    setState(() => _section++);
                                    _scrollController.jumpTo(0);
                                  }
                                } else if (_validateSection(fields)) {
                                  _save(last ? _section : _section + 1,
                                      submit: last);
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
