import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:cysvet_app/app/app_shell.dart';
import 'package:cysvet_app/core/presentation/async_value_view.dart';
import 'package:cysvet_app/core/utils/formatters.dart';
import 'package:cysvet_app/core/widgets/app_button.dart';
import 'package:cysvet_app/core/widgets/app_card.dart';
import 'package:cysvet_app/core/widgets/app_text_field.dart';
import 'package:cysvet_app/core/widgets/empty_state.dart';
import 'package:cysvet_app/core/widgets/status_badge.dart';
import 'package:cysvet_app/models/animal_forecast.dart';
import 'package:cysvet_app/models/animal_summary_model.dart';
import 'package:cysvet_app/models/today_summary.dart';
import 'package:cysvet_app/models/visit_action_hint.dart';
import 'package:cysvet_app/providers/today_provider.dart';

/// Tela inicial do celular: as fazendas, cada uma com quantos animais precisam
/// de atenção. Tocar numa fazenda abre o que fazer nela.
class TodayPage extends ConsumerWidget {
  const TodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(todayFarmsProvider);
    final loadedFarms = farms.maybeWhen(
      data: (items) => items.isEmpty ? null : items,
      orElse: () => null,
    );

    return _TodayScaffold(
      onRefresh: () => ref.refresh(todayFarmsProvider.future),
      header: const PageTitle(
        title: 'Hoje',
        subtitle: 'Escolha a fazenda para ver o que fazer.',
      ),
      children: [
        if (loadedFarms == null)
          // Carregando, erro ou nenhuma fazenda.
          AsyncValueView<List<TodayFarm>>(
            value: farms,
            onRetry: () => ref.invalidate(todayFarmsProvider),
            isEmpty: (items) => items.isEmpty,
            emptyMessage: 'Nenhuma propriedade ativa. Cadastre em Propriedades.',
            builder: (_) => const SizedBox.shrink(),
          )
        else
          for (final farm in loadedFarms) _FarmTile(farm: farm),
      ],
    );
  }
}

/// Estrutura comum das telas de Hoje: cabeçalho padrão ([PageTitle]) e o
/// conteúdo com o mesmo espaçamento das outras telas.
class _TodayScaffold extends StatelessWidget {
  const _TodayScaffold({
    required this.onRefresh,
    required this.header,
    required this.children,
  });

  final Future<void> Function() onRefresh;
  final Widget header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: onRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: header),
              SliverPadding(
                padding: PageTitle.contentPadding(context),
                sliver: SliverList.list(children: children),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FarmTile extends StatelessWidget {
  const _FarmTile({required this.farm});

  final TodayFarm farm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final attention = farm.summary.animalsNeedingAttention;
    final lastVisit = farm.lastVisit;
    final details = [
      '${farm.summary.totalAnimals} animais',
      if (lastVisit != null) 'última visita ${formatDate(lastVisit)}',
    ].join(' · ');

    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      borderRadius: 18,
      shadow: false,
      borderColor: colorScheme.outline.withValues(alpha: 0.22),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => context.go('/hoje/${farm.property.id}'),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        farm.property.nome,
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
                        details,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _AttentionBadge(count: attention),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AttentionBadge extends StatelessWidget {
  const _AttentionBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return const StatusBadge(
        label: 'Em dia',
        type: StatusBadgeType.success,
        icon: Icons.check_circle_outline,
      );
    }
    return StatusBadge(
      label: '$count atenção',
      type: StatusBadgeType.warning,
      icon: Icons.warning_amber_rounded,
    );
  }
}

/// O que fazer numa fazenda: nova visita, busca por brinco, animais que
/// precisam de atenção (agrupados) e os próximos 30 dias.
class TodayFarmPage extends ConsumerStatefulWidget {
  const TodayFarmPage({super.key, required this.propertyId});

  final int propertyId;

  @override
  ConsumerState<TodayFarmPage> createState() => _TodayFarmPageState();
}

class _TodayFarmPageState extends ConsumerState<TodayFarmPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final farms = ref.watch(todayFarmsProvider);
    final loadedFarms = farms.maybeWhen(
      data: (items) => items,
      orElse: () => null,
    );
    final farm = loadedFarms
        ?.where((item) => item.property.id == widget.propertyId)
        .firstOrNull;

    Future<void> refresh() => ref.refresh(todayFarmsProvider.future);

    if (farm == null) {
      return _TodayScaffold(
        onRefresh: refresh,
        header: const PageTitle(title: 'Fazenda', backRoute: '/hoje'),
        children: [
          if (loadedFarms == null)
            AsyncValueView<List<TodayFarm>>(
              value: farms,
              onRetry: () => ref.invalidate(todayFarmsProvider),
              builder: (_) => const SizedBox.shrink(),
            )
          else
            const EmptyState(
              title: 'Fazenda não encontrada',
              message: 'Ela pode ter sido arquivada.',
            ),
        ],
      );
    }

    return _buildFarm(context, farm, refresh);
  }

  Widget _buildFarm(
    BuildContext context,
    TodayFarm farm,
    Future<void> Function() onRefresh,
  ) {
    final summary = farm.summary;
    final query = _search.trim();
    final found = query.isEmpty
        ? const <AnimalSummaryModel>[]
        : (farm.animals.where((animal) => animal.codigo.contains(query)).toList()
            ..sort((a, b) => a.codigo.compareTo(b.codigo)));
    final lastVisit = farm.lastVisit;

    return _TodayScaffold(
      onRefresh: onRefresh,
      header: PageTitle(
        title: farm.property.nome,
        subtitle: [
          '${summary.totalAnimals} animais',
          if (lastVisit != null) 'última visita ${formatDate(lastVisit)}',
        ].join(' · '),
        backRoute: '/hoje',
        headerButton: AppButton(
          text: 'Nova visita aqui',
          icon: const Icon(Icons.add, size: 18),
          onPressed: () =>
              context.go('/visitas/nova?propriedade=${farm.property.id}'),
        ),
      ),
      children: [
        AppTextField(
          label: 'Buscar brinco',
          prefixIcon: const Icon(Icons.search),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          clearable: true,
          onChanged: (value) => setState(() => _search = value),
        ),
        if (query.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            borderRadius: 18,
            shadow: false,
            borderColor: Theme.of(
              context,
            ).colorScheme.outline.withValues(alpha: 0.22),
            child: found.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text('Nenhum animal com o brinco "$query".'),
                  )
                : Column(
                    children: [
                      for (final animal in found.take(20))
                        _AnimalRow(
                          animal: animal,
                          detail: _animalDetail(animal),
                        ),
                    ],
                  ),
          ),
        ],
        const SizedBox(height: 28),
        _SectionTitle(
          summary.animalsNeedingAttention == 0
              ? 'Nenhum animal precisa de atenção agora'
              : 'Precisam de atenção (${summary.animalsNeedingAttention})',
        ),
        for (final kind in VisitActionKind.values)
          if (summary.byKind[kind]!.isNotEmpty)
            _ActionGroup(kind: kind, actions: summary.byKind[kind]!),
        const SizedBox(height: 28),
        _SectionTitle('Próximos $diasProximosEventos dias'),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _CountBadge(label: 'Partos', count: summary.upcomingCalvings),
            _CountBadge(label: 'Secagens', count: summary.upcomingDryOffs),
            _CountBadge(label: 'Pré-parto', count: summary.upcomingPrepartum),
          ],
        ),
      ],
    );
  }

  String _animalDetail(AnimalSummaryModel animal) {
    final hoje = DateTime.now();
    final status = animal.statusReprodutivo?.label ?? 'Sem situação';
    final forecast = AnimalForecast.of(animal, hoje);
    if (forecast == null) return status;
    return [
      '$status · ${forecast.diasGestacao} d',
      if (!forecast.jaSeca) 'Secar ${formatDate(forecast.secagem)}',
      'Parto ${formatDate(forecast.parto)}',
    ].join(' · ');
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.onSurface,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _ActionGroup extends StatelessWidget {
  const _ActionGroup({required this.kind, required this.actions});

  final VisitActionKind kind;
  final List<TodayAction> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final urgent = actions.where((action) => action.hint.urgent).length;

    return AppCard(
      margin: const EdgeInsets.only(top: 10),
      padding: EdgeInsets.zero,
      borderRadius: 18,
      shadow: false,
      borderColor: colorScheme.outline.withValues(alpha: 0.22),
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          title: Text(
            kind.title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: urgent == 0
              ? null
              : Text(
                  '$urgent atrasados',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
          trailing: StatusBadge(
            label: '${actions.length}',
            type: urgent == 0 ? StatusBadgeType.info : StatusBadgeType.error,
          ),
          children: [
            for (final action in actions)
              _AnimalRow(
                animal: action.animal,
                detail: action.hint.label,
                urgent: action.hint.urgent,
              ),
          ],
        ),
      ),
    );
  }
}

class _AnimalRow extends StatelessWidget {
  const _AnimalRow({
    required this.animal,
    required this.detail,
    this.urgent = false,
  });

  final AnimalSummaryModel animal;
  final String detail;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      minTileHeight: 48,
      title: Text(
        animal.codigo.isEmpty ? 'Sem brinco' : animal.codigo,
        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        detail,
        style: urgent
            ? theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w700,
              )
            : theme.textTheme.bodyMedium,
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      label: '$label: $count',
      type: count == 0 ? StatusBadgeType.neutral : StatusBadgeType.info,
    );
  }
}
