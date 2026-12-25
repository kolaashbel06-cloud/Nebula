import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/search_result_model.dart';
import 'package:url_launcher/url_launcher.dart';

/// Icône d'un site (favicon), avec une icône de secours.
class Favicon extends StatelessWidget {
  const Favicon({super.key, required this.domain, this.size = 24});

  final String domain;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 2),
      child: Image.network(
        'https://www.google.com/s2/favicons?domain=$domain&sz=64',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => Container(
          width: size,
          height: size,
          color: p.surfaceHigh,
          child: Icon(Icons.public_rounded, size: size * 0.62, color: p.muted),
        ),
      ),
    );
  }
}

/// « 🌐🌐🌐 7 sources » : ouvre la liste des sources.
class SourcesChip extends StatelessWidget {
  const SourcesChip({super.key, required this.sources});

  final List<SearchResult> sources;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final shown = sources.take(3).toList();
    const size = 26.0;
    const overlap = 17.0;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
      onTap: () => showSourcesSheet(context, sources),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: size + (shown.length - 1) * overlap,
              height: size,
              child: Stack(
                children: [
                  for (var i = 0; i < shown.length; i++)
                    Positioned(
                      left: i * overlap,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: p.bg, width: 2),
                        ),
                        child: Favicon(domain: shown[i].domain, size: size - 4),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${sources.length} source${sources.length > 1 ? 's' : ''}',
              style: TextStyle(color: p.muted, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showSourcesSheet(BuildContext context, List<SearchResult> sources) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _SourcesSheet(sources: sources),
  );
}

class _SourcesSheet extends StatelessWidget {
  const _SourcesSheet({required this.sources});

  final List<SearchResult> sources;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.82),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 28),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Expanded(
                    child: Center(
                      child: Text('Sources',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                itemCount: sources.length,
                separatorBuilder: (context, i) => Divider(height: 1, color: p.border),
                itemBuilder: (context, i) {
                  final s = sources[i];
                  return InkWell(
                    onTap: () async {
                      try {
                        await launchUrl(Uri.parse(s.url),
                            mode: LaunchMode.externalApplication);
                      } catch (_) {}
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.title.isEmpty ? s.domain : s.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 18.5, height: 1.25),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Favicon(domain: s.domain, size: 26),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  s.domain,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 16),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
