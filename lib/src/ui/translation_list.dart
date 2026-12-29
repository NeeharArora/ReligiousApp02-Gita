import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/library.dart';
import '../data/scripture.dart';
import '../services/translation_store.dart';

/// Choose a translation, and download or remove the ones that are not built in.
class TranslationList extends StatelessWidget {
  const TranslationList({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Column(
      children: [
        for (final info in translationCatalog)
          // Until the downloads have a host, only usable ones are listed.
          if (state.translations.isInstalled(info) ||
              state.translations.canDownload)
            _tile(context, state, info),
      ],
    );
  }

  Widget _tile(BuildContext context, AppState state, TranslationInfo info) {
    final installed = state.translations.isInstalled(info);
    final chosen = state.translation.id == info.id;
    final progress = state.downloadProgress(info);
    final megabytes = (info.downloadBytes ?? 0) / 1000000;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(
        chosen ? Icons.check_circle_rounded : Icons.circle_outlined,
        color: chosen
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.outline,
      ),
      title: Text(info.name),
      subtitle: Text(
        info.isBuiltIn || installed
            ? info.description
            : '${info.description}. ${megabytes.toStringAsFixed(1)} MB',
      ),
      enabled: installed,
      selected: chosen,
      onTap: installed ? () => state.setTranslation(info) : null,
      trailing: info.isBuiltIn
          ? null
          : progress != null
          ? SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(
                value: progress == 0 ? null : progress,
                strokeWidth: 3,
              ),
            )
          : installed
          ? IconButton(
              tooltip: 'Remove ${info.name}',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => state.removeTranslation(info),
            )
          : IconButton(
              tooltip: 'Download ${info.name}',
              icon: const Icon(Icons.download_outlined),
              onPressed: () => _download(context, state, info),
            ),
    );
  }

  Future<void> _download(
    BuildContext context,
    AppState state,
    TranslationInfo info,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await state.downloadTranslation(info);
      messenger.showSnackBar(
        SnackBar(content: Text('${info.name} is ready to use offline.')),
      );
    } on DownloadException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'This translation could not be saved. Please try again.',
          ),
        ),
      );
    }
  }
}
