import 'package:cysvet_app/app/theme.dart';
import 'package:cysvet_app/core/constants/app_constants.dart';
import 'package:cysvet_app/core/widgets/property_filter_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cysvet_app/app/app_shell.dart';
import 'package:cysvet_app/core/presentation/app_scaffold_messenger.dart';
import 'package:cysvet_app/core/presentation/async_value_view.dart';
import 'package:cysvet_app/core/utils/formatters.dart';
import 'package:cysvet_app/core/widgets/app_button.dart';
import 'package:cysvet_app/core/widgets/app_card.dart';
import 'package:cysvet_app/core/widgets/search_card.dart';
import 'package:cysvet_app/core/widgets/sync_status_indicator.dart';
import 'package:cysvet_app/local/visits_local_store.dart';
import 'package:cysvet_app/filters/visit_filter.dart';
import 'package:cysvet_app/providers/properties_provider.dart';
import 'package:cysvet_app/providers/visit_in_progress_provider.dart';
import 'package:cysvet_app/models/property_summary_model.dart';
import 'package:cysvet_app/providers/visits_provider.dart';
import 'package:cysvet_app/models/visit_summary_model.dart';
import 'visit_report_page.dart';

class VisitsPage extends ConsumerWidget {
  const VisitsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visits = ref.watch(visitsProvider);
    // Mobile: estado local (rascunho/sync) por idExterno. Vazio no desktop/web.
    final localRecords =
        ref.watch(localVisitRecordsProvider).asData?.value ??
        const <String, LocalVisitRecord>{};
    final properties = ref.watch(propertiesProvider);
    final selectedPropertyId = ref.watch(visitsPropertyFilterProvider);
    final searchQuery = ref.watch(visitsSearchQueryProvider);
    final inProgress = ref.watch(visitInProgressProvider);
    final propertyOptions =
        properties.asData?.value ?? const <PropertySummaryModel>[];
    final propertyById = {
      for (final property in propertyOptions) property.id: property,
    };
    final theme = Theme.of(context);
    final loadedVisits = visits.maybeWhen(
      data: (items) => items,
      orElse: () => null,
    );
    final filteredVisits = loadedVisits == null
        ? const <VisitSummaryModel>[]
        : _filterVisits(loadedVisits, searchQuery, propertyById);

    ref.listen<VisitSummaryModel?>(savedVisitProvider, (previous, next) {
      if (next == null) return;

      final currentFilter = ref.read(visitsPropertyFilterProvider);
      if (currentFilter != null && currentFilter != next.idPropriedade) {
        ref.read(visitsPropertyFilterProvider.notifier).set(next.idPropriedade);
        return;
      }

      ref.invalidate(visitsProvider);
    });

    void createVisit() {
      // Há uma visita aberta: o botão do cabeçalho volta para ela.
      if (inProgress != null) {
        context.go(inProgress.route);
        return;
      }
      if (propertyOptions.isEmpty) {
        showAppWarning('Carregue ou cadastre uma propriedade antes da visita.');
        return;
      }

      final query = selectedPropertyId == null
          ? ''
          : '?propriedade=$selectedPropertyId';
      context.go('/visitas/nova$query');
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(visitsProvider.future),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: PageTitle(
                  title: 'Visitas',
                  subtitle:
                      'Registre atendimentos, acompanhe visitas e gere relatórios técnicos.',
                  headerButton: AppButton(
                    text: inProgress == null
                        ? 'Nova visita'
                        : 'Continuar visita',
                    icon: Icon(
                      inProgress == null ? Icons.add : Icons.play_arrow_rounded,
                      size: 18,
                    ),
                    onPressed: createVisit,
                  ),
                ),
              ),
              SliverPadding(
                padding: PageTitle.contentPadding(context),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _VisitsToolbar(
                        searchQuery: searchQuery,
                        properties: propertyOptions,
                        selectedPropertyId: selectedPropertyId,
                        onSearchChanged: (value) {
                          ref.read(visitsSearchQueryProvider.notifier).state =
                              value;
                        },
                        onPropertyChanged: (value) {
                          ref
                              .read(visitsPropertyFilterProvider.notifier)
                              .set(value);
                        },
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 28)),
                    if (inProgress != null) ...[
                      SliverToBoxAdapter(
                        child: _VisitInProgressCard(
                          visit: inProgress,
                          onContinue: () => context.go(inProgress.route),
                          onDiscard: () {
                            final notifier = ref.read(
                              visitInProgressProvider.notifier,
                            );
                            notifier.clear();
                            showAppUndo(
                              'Visita em andamento descartada.',
                              onUndo: () => notifier.remember(inProgress),
                            );
                          },
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 20)),
                    ],
                    if (filteredVisits.isNotEmpty)
                      _VisitsGrid(
                        visits: filteredVisits,
                        propertyById: propertyById,
                        localRecords: localRecords,
                        onEdit: (visit) => context.go(
                          '/visitas/editar/${Uri.encodeComponent(visit.idExterno)}',
                        ),
                        onOpen: (visit) {
                          final property = propertyById[visit.idPropriedade];
                          final propertyName =
                              property?.nome ?? visit.idExternoPropriedade;

                          context.go(
                            '/visitas/${visit.id}/detalhes',
                            extra: VisitReportRouteData(
                              visit: visit,
                              propertyName: propertyName,
                              property: property,
                              returnRoute: '/visitas',
                            ),
                          );
                        },
                      )
                    else
                      // Carregando, erro, nenhuma visita ou nenhuma no filtro.
                      SliverToBoxAdapter(
                        child: AsyncValueView<List<VisitSummaryModel>>(
                          value: visits,
                          loadingMessage: 'Buscando visitas...',
                          emptyMessage:
                              'Nenhuma visita encontrada para o filtro atual.',
                          isEmpty: (items) => items.isEmpty,
                          onRetry: () => ref.invalidate(visitsProvider),
                          builder: (_) => const _VisitsEmptyState(),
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

class _VisitsToolbar extends StatefulWidget {
  const _VisitsToolbar({
    required this.searchQuery,
    required this.properties,
    required this.selectedPropertyId,
    required this.onSearchChanged,
    required this.onPropertyChanged,
  });

  final String searchQuery;
  final List<PropertySummaryModel> properties;
  final int? selectedPropertyId;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<int?> onPropertyChanged;

  @override
  State<_VisitsToolbar> createState() => _VisitsToolbarState();
}

class _VisitsToolbarState extends State<_VisitsToolbar> {
  bool _filtersOpen = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = MediaQuery.sizeOf(context).width < MOBILE_WIDTH;
        final stacked = constraints.maxWidth < 760;
        final search = SearchCard(
          value: widget.searchQuery,
          labelText: 'Pesquisar visitas',
          onChanged: widget.onSearchChanged,
        );
        final propertyFilter = PropertyFilterCard(
          properties: widget.properties,
          selectedPropertyId: widget.selectedPropertyId,
          labelText: 'Propriedade',
          allPropertiesText: 'Todas',
          onChanged: widget.onPropertyChanged,
        );

        final filterButton = Tooltip(
          message: _filtersOpen ? 'Ocultar filtros' : 'Mostrar filtros',
          child: AppButton(
            outlined: _filtersOpen,
            onPressed: () {
              setState(() => _filtersOpen = !_filtersOpen);
            },
            child: Icon(
              _filtersOpen
                  ? Icons.filter_alt_off_outlined
                  : Icons.filter_alt_outlined,
            ),
          ),
        );

        if (isMobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 10),
                  filterButton,
                ],
              ),
              if (_filtersOpen) ...[const SizedBox(height: 10), propertyFilter],
            ],
          );
        }

        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [search, const SizedBox(height: 10), propertyFilter],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: search),
            const SizedBox(width: 14),
            SizedBox(width: 230, child: propertyFilter),
          ],
        );
      },
    );
  }
}

class _VisitsGrid extends StatelessWidget {
  const _VisitsGrid({
    required this.visits,
    required this.propertyById,
    required this.localRecords,
    required this.onEdit,
    required this.onOpen,
  });

  final List<VisitSummaryModel> visits;
  final Map<int, PropertySummaryModel> propertyById;
  final Map<String, LocalVisitRecord> localRecords;
  final ValueChanged<VisitSummaryModel> onEdit;
  final ValueChanged<VisitSummaryModel> onOpen;

  // Sliver para montar só os cartões visíveis; um GridView com shrinkWrap
  // dentro da rolagem da página montava todos (ver diagnóstico de 16/09/2026).
  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final columns = width >= 1060
            ? 3
            : width >= 700
            ? 2
            : 1;

        return SliverGrid.builder(
          itemCount: visits.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 22,
            mainAxisSpacing: 22,
            // Espaço extra para o status de sincronização (só mobile).
            mainAxisExtent: localRecords.isEmpty ? 395 : 425,
          ),
          itemBuilder: (context, index) {
            final visit = visits[index];
            final property = propertyById[visit.idPropriedade];

            final localRecord = localRecords[visit.idExterno];

            return _VisitCard(
              visit: visit,
              propertyName: property?.nome ?? visit.idExternoPropriedade,
              localRecord: localRecord,
              onEdit: localRecord == null ? null : () => onEdit(visit),
              onTap: () => onOpen(visit),
            );
          },
        );
      },
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.visit,
    required this.propertyName,
    required this.onTap,
    this.localRecord,
    this.onEdit,
  });

  final VisitSummaryModel visit;
  final String propertyName;
  final VoidCallback onTap;

  /// Só no mobile: estado local da visita e ação de editar/continuar.
  final LocalVisitRecord? localRecord;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final pregnantCount = visit.animais.where(_isPregnant).length;

    return AppCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(18),
      shadow: false,
      borderColor: colorScheme.outline.withValues(alpha: 0.22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          /// Cabeçalho
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _VisitDateBadge(date: visit.dataVisita),
              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _dashIfBlank(propertyName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colorScheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _protocolLabel(visit),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (localRecord != null) ...[
                      const SizedBox(height: 8),
                      Tooltip(
                        message: localRecord!.syncError ?? '',
                        child: SyncStatusIndicator(
                          status: localRecord!.syncStatus,
                          compact: true,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          /// Veterinário
          _VisitInfoLine(
            icon: Icons.badge_outlined,
            text: _dashIfBlank(visit.nomeUsuario),
          ),

          const SizedBox(height: 8),

          /// Data
          _VisitInfoLine(
            icon: Icons.calendar_today_outlined,
            text: formatDate(visit.dataVisita),
          ),

          const SizedBox(height: 16),

          /// Indicadores
          Row(
            children: [
              Expanded(
                child: _VisitMetricTile(
                  label: 'Animais',
                  value: visit.animais.length.toString(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VisitMetricTile(
                  label: 'Prenhas',
                  value: pregnantCount == 0 ? '--' : pregnantCount.toString(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VisitMetricTile(
                  label: 'Prenhez',
                  value: _pregnancyRateLabel(visit),
                  highlighted: true,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          /// Próximo passo
          _NextStepPreview(text: _nextStepText(visit)),

          const SizedBox(height: 16),

          if (localRecord?.isDraft == true)
            AppButton(
              text: 'Continuar visita',
              height: 46,
              expanded: true,
              borderRadius: 10,
              icon: const Icon(Icons.edit_outlined, size: 18),
              trailingIcon: const Icon(Icons.chevron_right_rounded, size: 22),
              onPressed: onEdit,
            )
          else
            Row(
              children: [
                if (onEdit != null) ...[
                  Tooltip(
                    message: 'Editar visita',
                    child: AppButton(
                      outlined: true,
                      width: 46,
                      height: 46,
                      borderRadius: 10,
                      onPressed: onEdit,
                      child: const Icon(Icons.edit_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: AppButton(
                    text: 'Ver relatório',
                    height: 46,
                    expanded: true,
                    outlined: true,
                    borderRadius: 10,
                    icon: const Icon(Icons.description_outlined, size: 18),
                    trailingIcon: const Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                    ),
                    onPressed: onTap,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Visita aberta no formulário e ainda não salva, no topo da lista.
class _VisitInProgressCard extends StatelessWidget {
  const _VisitInProgressCard({
    required this.visit,
    required this.onContinue,
    required this.onDiscard,
  });

  final VisitInProgress visit;
  final VoidCallback onContinue;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final date = parseDateInput(visit.dataVisita);
    final collected = visit.collectedCount;
    final pregnant = visit.entries
        .where(
          (entry) =>
              visit.reviewedAnimalIds.contains(entry.animalId) &&
              _isPregnant(entry),
        )
        .length;

    return AppCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(18),
      shadow: false,
      borderColor: colorScheme.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _VisitDateBadge(date: date),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'EM ANDAMENTO · NÃO SALVA',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onPrimary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _dashIfBlank(visit.propertyName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colorScheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _VisitMetricTile(
                  label: 'Coletados',
                  value: '$collected de ${visit.entries.length}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VisitMetricTile(
                  label: 'Prenhas',
                  value: pregnant == 0 ? '--' : pregnant.toString(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Tooltip(
                message: 'Descartar visita em andamento',
                child: AppButton(
                  outlined: true,
                  width: 46,
                  height: 46,
                  borderRadius: 10,
                  onPressed: onDiscard,
                  child: const Icon(Icons.delete_outline, size: 20),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  text: 'Continuar visita',
                  height: 46,
                  expanded: true,
                  borderRadius: 10,
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  trailingIcon: const Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                  ),
                  onPressed: onContinue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VisitDateBadge extends StatelessWidget {
  const _VisitDateBadge({required this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary2 = AppTheme.primary2Color;

    const months = [
      'JAN',
      'FEV',
      'MAR',
      'ABR',
      'MAI',
      'JUN',
      'JUL',
      'AGO',
      'SET',
      'OUT',
      'NOV',
      'DEZ',
    ];

    final day = date?.day.toString().padLeft(2, '0') ?? '--';
    final month = date != null ? months[date!.month - 1] : '---';

    return Container(
      width: 56,
      height: 58,
      decoration: BoxDecoration(
        color: primary2.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            day,
            style: theme.textTheme.titleLarge?.copyWith(
              color: primary2,
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            month,
            style: theme.textTheme.labelSmall?.copyWith(
              color: primary2,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.7,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _VisitInfoLine extends StatelessWidget {
  const _VisitInfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final textColor = colorScheme.onSurfaceVariant;

    return Row(
      children: [
        Icon(icon, size: 17, color: textColor),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _VisitMetricTile extends StatelessWidget {
  const _VisitMetricTile({
    required this.label,
    required this.value,
    this.highlighted = false,
  });

  final String label;
  final String value;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primary2 = AppTheme.primary2Color;

    final backgroundColor = highlighted
        ? primary2
        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.38);

    final valueColor = highlighted ? Colors.white : colorScheme.onSurface;

    final labelColor = highlighted
        ? Colors.white.withValues(alpha: 0.88)
        : colorScheme.onSurfaceVariant;

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: highlighted
            ? null
            : Border.all(color: colorScheme.outline.withValues(alpha: 0.22)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w900,
              height: 1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: labelColor,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _NextStepPreview extends StatelessWidget {
  const _NextStepPreview({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primary2 = AppTheme.primary2Color;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: primary2.withValues(alpha: 0.075),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.flag_outlined,
                size: 17,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                'PRÓXIMO PASSO',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _VisitsEmptyState extends StatelessWidget {
  const _VisitsEmptyState();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      borderRadius: 12,
      shadow: false,
      child: Text(
        'Nenhuma visita encontrada para os filtros atuais.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}

List<VisitSummaryModel> _filterVisits(
  List<VisitSummaryModel> visits,
  String query,
  Map<int, PropertySummaryModel> propertyById,
) {
  final normalizedQuery = query.trim().normalize();
  if (normalizedQuery.isEmpty) return visits;

  return visits
      .where((visit) {
        final propertyName =
            propertyById[visit.idPropriedade]?.nome ??
            visit.idExternoPropriedade;
        final searchableText = [
          propertyName,
          visit.idExterno,
          visit.nomeUsuario ?? '',
          visit.observacoes ?? '',
          formatDate(visit.dataVisita),
          _protocolLabel(visit),
        ].join(' ').normalize();

        return searchableText.contains(normalizedQuery);
      })
      .toList(growable: false);
}

String _protocolLabel(VisitSummaryModel visit) {
  final animals = visit.animais;
  if (animals.isEmpty) return 'Visita técnica';

  final hasDiagnosis = animals.any(
    (animal) =>
        _cleanText(animal.diagnostico) != null ||
        _isPregnant(animal) ||
        _isEmptyReproductive(animal),
  );
  final hasProtocol = animals.any(
    (animal) =>
        _cleanText(animal.decisao) != null ||
        animal.dataUltimaIa != null ||
        animal.numeroIaRecebida != null,
  );

  if (hasProtocol && hasDiagnosis) return 'IATF + Diagnóstico';
  if (hasProtocol) return 'IATF / Protocolo reprodutivo';
  if (hasDiagnosis) return 'Diagnóstico reprodutivo';
  return 'Conferência técnica';
}

String _nextStepText(VisitSummaryModel visit) {
  final steps = <_VisitNextStep>[];

  for (final animal in visit.animais) {
    final identification =
        _cleanText(animal.animalCodigo) ??
        _cleanText(animal.animalIdExterno) ??
        'animal';

    if (animal.previsaoSecagem != null) {
      steps.add(
        _VisitNextStep(
          date: animal.previsaoSecagem!,
          text: 'Secagem prevista para $identification.',
        ),
      );
    }

    if (animal.dataPreParto != null) {
      steps.add(
        _VisitNextStep(
          date: animal.dataPreParto!,
          text: 'Pré-parto previsto para $identification.',
        ),
      );
    }

    if (animal.previsaoParto != null) {
      steps.add(
        _VisitNextStep(
          date: animal.previsaoParto!,
          text: 'Parto previsto para $identification.',
        ),
      );
    }
  }

  steps.sort((a, b) => a.date.compareTo(b.date));

  if (steps.isEmpty) {
    return _cleanText(visit.observacoes) ?? 'Próximos passos pendentes.';
  }

  final first = steps.first;
  return '${formatDate(first.date)} - ${first.text}';
}

String _pregnancyRateLabel(VisitSummaryModel visit) {
  final pregnant = visit.animais.where(_isPregnant).length;
  final empty = visit.animais.where(_isEmptyReproductive).length;
  final denominator = pregnant + empty;
  if (denominator == 0) return '--';

  return formatPercent(pregnant / denominator);
}

bool _isPregnant(VisitAnimalEntryModel entry) {
  if (_isEmptyReproductive(entry)) return false;
  if (entry.diasPrenhez != null) return true;

  return _containsAny(_reproductiveText(entry), const [
    'prenhe',
    'prenha',
    'prenhez',
    'positivo',
    'gestante',
  ]);
}

bool _isEmptyReproductive(VisitAnimalEntryModel entry) {
  return _containsAny(_reproductiveText(entry), const [
    'vazia',
    'vazio',
    'negativo',
    'nao prenha',
    'nao gestante',
  ]);
}

String _reproductiveText(VisitAnimalEntryModel entry) {
  return [
    entry.situacaoReprodutiva,
    entry.decisao,
    entry.diagnostico,
  ].whereType<String>().join(' ');
}

bool _containsAny(String value, List<String> terms) {
  final normalized = value.normalize();
  return terms.any((term) => normalized.contains(term.normalize()));
}

String? _cleanText(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}

String _dashIfBlank(String? value) {
  return _cleanText(value) ?? '--';
}

class _VisitNextStep {
  const _VisitNextStep({required this.date, required this.text});

  final DateTime date;
  final String text;
}
