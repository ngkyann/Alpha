import 'package:alpha/core/constants.dart';
import 'package:alpha/screens/chat/prompt_service.dart';
import 'package:alpha/services/atl_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app_wrapper.dart';

void main() {
  test('PromptService matches exact ATL tags and ignores duplicates', () async {
    await resetTestPreferences({
      PreferenceKeys.atlRules: '''
[list]: Always reply using bullet points.
[summary] : Provide a concise summary first.
[list:csv]: Output valid CSV format.
[short]: Keep answer concise.
''',
    });

    final promptService = PromptService(atlService: AtlService());
    final prompt = await promptService.buildSystemPrompt(
      'Please summarize [list], [summary], and again [list] nicely.',
    );

    expect(prompt, contains('Always reply using bullet points.'));
    expect(prompt, contains('Provide a concise summary first.'));
    expect(prompt, isNot(contains('Output valid CSV format.')));
    expect(prompt, isNot(contains('Keep answer concise.')));

    final concise = await promptService.buildSystemPrompt(
      'Please summarize [list].',
      concise: true,
    );
    expect(concise.length, lessThan(prompt.length ~/ 2));
    expect(concise, contains('Always reply using bullet points.'));

    final tags = await promptService.listAvailableTags();
    expect(tags, ['[list]', '[summary]', '[list:csv]', '[short]']);

    final fullCompressed = await promptService.buildSystemPrompt(
      'Continue project',
      compressedContextSummary: 'Discussed Alpha architecture and SQLite v8.',
    );
    expect(
      fullCompressed,
      contains('Discussed Alpha architecture and SQLite v8.'),
    );

    final conciseCompressed = await promptService.buildSystemPrompt(
      'Continue project',
      concise: true,
      compressedContextSummary: 'Discussed Alpha architecture and SQLite v8.',
    );
    expect(
      conciseCompressed,
      contains('Discussed Alpha architecture and SQLite v8.'),
    );
  });
}
