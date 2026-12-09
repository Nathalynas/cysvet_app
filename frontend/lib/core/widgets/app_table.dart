import 'package:cysvet_app/core/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:cysvet_app/core/widgets/app_button.dart';

class AppTableColumn<T> {
  const AppTableColumn({
    required this.label,
    required this.cellBuilder,
    this.mobileCellBuilder,
    this.flex = 1,
    this.alignment = Alignment.center,
    this.headerAlignment,
    this.mobileLabel,
  });

  final String label;
  final String? mobileLabel;
  final Widget Function(BuildContext context, T item) cellBuilder;
  final Widget Function(BuildContext context, T item)? mobileCellBuilder;
  final int flex;
  final AlignmentGeometry alignment;
  final AlignmentGeometry? headerAlignment;
}

class AppTable<T> extends StatelessWidget {
  const AppTable({
    super.key,
    required this.rows,
    required this.columns,
    this.mobileTitleBuilder,
    this.footerLabel,
    this.emptyMessage = 'Nenhum registro encontrado.',
    this.mobileBreakpoint = 720,
    this.equalColumnWidth = false,
    this.borderColor,
    this.borderRadius = 20,
    this.shadow = true,
    this.onRowTap,
    this.enableRowHover = true,
    this.pageSize,
  });

  final List<T> rows;
  final List<AppTableColumn<T>> columns;
  final Widget Function(BuildContext context, T item)? mobileTitleBuilder;
  final String? footerLabel;
  final String emptyMessage;
  final double mobileBreakpoint;
  final bool equalColumnWidth;
  final Color? borderColor;
  final double borderRadius;
  final bool shadow;
  final ValueChanged<T>? onRowTap;
  final bool enableRowHover;

  /// Linhas montadas por vez na tabela larga; o rodapé oferece "Mostrar
  /// mais". A tabela é uma coluna inteira (não rola sozinha), então centenas
  /// de linhas com muitas colunas travavam a tela. Nulo mostra todas.
  final int? pageSize;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileBreakpoint) {
          return _AppTableCards<T>(
            rows: rows,
            columns: columns,
            titleBuilder: mobileTitleBuilder,
            footerLabel: footerLabel,
            emptyMessage: emptyMessage,
            borderColor: borderColor,
            borderRadius: borderRadius,
            shadow: shadow,
            onRowTap: onRowTap,
            enableRowHover: enableRowHover,
          );
        }

        return _AppTableGrid<T>(
          rows: rows,
          columns: columns,
          footerLabel: footerLabel,
          emptyMessage: emptyMessage,
          equalColumnWidth: equalColumnWidth,
          borderColor: borderColor,
          borderRadius: borderRadius,
          shadow: shadow,
          onRowTap: onRowTap,
          enableRowHover: enableRowHover,
          pageSize: pageSize,
        );
      },
    );
  }
}

class _AppTableGrid<T> extends StatefulWidget {
  const _AppTableGrid({
    required this.rows,
    required this.columns,
    required this.footerLabel,
    required this.emptyMessage,
    required this.equalColumnWidth,
    required this.borderColor,
    required this.borderRadius,
    required this.shadow,
    required this.onRowTap,
    required this.enableRowHover,
    required this.pageSize,
  });

  final List<T> rows;
  final List<AppTableColumn<T>> columns;
  final String? footerLabel;
  final String emptyMessage;
  final bool equalColumnWidth;
  final Color? borderColor;
  final double borderRadius;
  final bool shadow;
  final ValueChanged<T>? onRowTap;
  final bool enableRowHover;
  final int? pageSize;

  @override
  State<_AppTableGrid<T>> createState() => _AppTableGridState<T>();
}

class _AppTableGridState<T> extends State<_AppTableGrid<T>> {
  late int _visibleCount = widget.pageSize ?? 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final pageSize = widget.pageSize;
    final allRows = widget.rows;
    final rows = pageSize == null || allRows.length <= _visibleCount
        ? allRows
        : allRows.sublist(0, _visibleCount);
    final hidden = allRows.length - rows.length;
    final step = pageSize ?? 0;
    final columns = widget.columns;
    final equalColumnWidth = widget.equalColumnWidth;
    final onRowTap = widget.onRowTap;
    final enableRowHover = widget.enableRowHover;
    final footerLabel = widget.footerLabel;
    final emptyMessage = widget.emptyMessage;
    final borderRadius = widget.borderRadius;
    final borderColor = widget.borderColor;
    final shadow = widget.shadow;

    return AppCard(
      padding: EdgeInsets.zero,
      borderRadius: borderRadius,
      borderColor: borderColor,
      shadow: shadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AppTableRow<T>(
            columns: columns,
            item: null,
            isHeader: true,
            backgroundColor: colorScheme.surface,
            equalColumnWidth: equalColumnWidth,
            enableHover: false,
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (var index = 0; index < rows.length; index++) ...[
              Divider(color: colorScheme.outline.withValues(alpha: 0.26)),
              _AppTableRow<T>(
                columns: columns,
                item: rows[index],
                backgroundColor: index.isEven
                    ? colorScheme.surface
                    : colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.28,
                      ),
                equalColumnWidth: equalColumnWidth,
                onTap: onRowTap,
                enableHover: enableRowHover,
              ),
            ],
          if (hidden > 0) ...[
            Divider(color: colorScheme.outline.withValues(alpha: 0.26)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              color: colorScheme.surface,
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Mostrando ${rows.length} de ${allRows.length}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  AppButton(
                    text: 'Mostrar mais ${hidden < step ? hidden : step}',
                    ghost: true,
                    height: 36,
                    onPressed: () =>
                        setState(() => _visibleCount = rows.length + step),
                  ),
                  AppButton(
                    text: 'Mostrar todos',
                    ghost: true,
                    height: 36,
                    onPressed: () =>
                        setState(() => _visibleCount = allRows.length),
                  ),
                ],
              ),
            ),
          ],
          if (footerLabel != null) ...[
            Divider(color: colorScheme.outline.withValues(alpha: 0.26)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              color: colorScheme.surface,
              child: Text(
                footerLabel,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AppTableRow<T> extends StatelessWidget {
  const _AppTableRow({
    required this.columns,
    required this.item,
    this.isHeader = false,
    this.backgroundColor,
    this.equalColumnWidth = false,
    this.onTap,
    this.enableHover = true,
  });

  final List<AppTableColumn<T>> columns;
  final T? item;
  final bool isHeader;
  final Color? backgroundColor;
  final bool equalColumnWidth;
  final ValueChanged<T>? onTap;
  final bool enableHover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 18,
        vertical: isHeader ? 15 : 16,
      ),
      child: Row(
        children: [
          for (var index = 0; index < columns.length; index++) ...[
            Expanded(
              flex: equalColumnWidth ? 1 : columns[index].flex,
              child: Align(
                alignment: isHeader
                    ? columns[index].headerAlignment ?? Alignment.center
                    : columns[index].alignment,
                child: isHeader
                    ? Text(
                        columns[index].label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                          height: 1.18,
                        ),
                      )
                    : DefaultTextStyle.merge(
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface,
                        ),
                        child: columns[index].cellBuilder(context, item as T),
                      ),
              ),
            ),
            if (index < columns.length - 1) const SizedBox(width: 14),
          ],
        ],
      ),
    );

    if (isHeader || item == null) {
      return ColoredBox(
        color: backgroundColor ?? Colors.transparent,
        child: content,
      );
    }

    if (!enableHover && onTap == null) {
      return ColoredBox(
        color: backgroundColor ?? Colors.transparent,
        child: content,
      );
    }

    return _HoverableAppTableRow<T>(
      item: item as T,
      backgroundColor: backgroundColor ?? Colors.transparent,
      hoverColor: colorScheme.primary.withValues(alpha: 0.045),
      enableHover: enableHover,
      onTap: onTap,
      child: content,
    );
  }
}

class _HoverableAppTableRow<T> extends StatefulWidget {
  const _HoverableAppTableRow({
    required this.item,
    required this.child,
    required this.backgroundColor,
    required this.hoverColor,
    required this.enableHover,
    required this.onTap,
  });

  final T item;
  final Widget child;
  final Color backgroundColor;
  final Color hoverColor;
  final bool enableHover;
  final ValueChanged<T>? onTap;

  @override
  State<_HoverableAppTableRow<T>> createState() =>
      _HoverableAppTableRowState<T>();
}

class _HoverableAppTableRowState<T> extends State<_HoverableAppTableRow<T>> {
  bool _hovered = false;

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final canTap = widget.onTap != null;
    final color = widget.enableHover && _hovered
        ? widget.hoverColor
        : widget.backgroundColor;

    Widget row = ColoredBox(color: color, child: widget.child);

    if (canTap) {
      row = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onTap!(widget.item),
        child: row,
      );
    }

    return MouseRegion(
      cursor: canTap ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: widget.enableHover ? (_) => _setHovered(true) : null,
      onExit: widget.enableHover ? (_) => _setHovered(false) : null,
      child: row,
    );
  }
}

class _AppTableCards<T> extends StatelessWidget {
  const _AppTableCards({
    required this.rows,
    required this.columns,
    required this.titleBuilder,
    required this.footerLabel,
    required this.emptyMessage,
    required this.borderColor,
    required this.borderRadius,
    required this.shadow,
    required this.onRowTap,
    required this.enableRowHover,
  });

  final List<T> rows;
  final List<AppTableColumn<T>> columns;
  final Widget Function(BuildContext context, T item)? titleBuilder;
  final String? footerLabel;
  final String emptyMessage;
  final Color? borderColor;
  final double borderRadius;
  final bool shadow;
  final ValueChanged<T>? onRowTap;
  final bool enableRowHover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (rows.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(24),
        borderRadius: borderRadius,
        borderColor: borderColor,
        shadow: shadow,
        child: Text(
          emptyMessage,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < rows.length; index++) ...[
          _TappableTableCard<T>(
            item: rows[index],
            onTap: onRowTap,
            borderRadius: borderRadius,
            enableHover: enableRowHover,
            child: AppCard(
              padding: const EdgeInsets.all(16),
              borderRadius: borderRadius,
              borderColor: borderColor,
              shadow: shadow,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (titleBuilder != null) ...[
                    titleBuilder!(context, rows[index]),
                    const SizedBox(height: 12),
                    Divider(color: colorScheme.outline.withValues(alpha: 0.7)),
                    const SizedBox(height: 10),
                  ],
                  for (
                    var columnIndex = 0;
                    columnIndex < columns.length;
                    columnIndex++
                  ) ...[
                    _AppTableCardField<T>(
                      label:
                          columns[columnIndex].mobileLabel ??
                          columns[columnIndex].label,
                      child:
                          columns[columnIndex].mobileCellBuilder?.call(
                            context,
                            rows[index],
                          ) ??
                          columns[columnIndex].cellBuilder(
                            context,
                            rows[index],
                          ),
                    ),
                    if (columnIndex < columns.length - 1)
                      const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          if (index < rows.length - 1) const SizedBox(height: 12),
        ],
        if (footerLabel != null) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            borderRadius: borderRadius,
            borderColor: borderColor,
            shadow: shadow,
            child: Text(
              footerLabel!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TappableTableCard<T> extends StatelessWidget {
  const _TappableTableCard({
    required this.item,
    required this.child,
    required this.borderRadius,
    required this.enableHover,
    this.onTap,
  });

  final T item;
  final Widget child;
  final double borderRadius;
  final bool enableHover;
  final ValueChanged<T>? onTap;

  @override
  Widget build(BuildContext context) {
    if (onTap == null && !enableHover) {
      return child;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(borderRadius),
        hoverColor: enableHover
            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.04)
            : Colors.transparent,
        onTap: onTap == null ? null : () => onTap!(item),
        child: child,
      ),
    );
  }
}

class _AppTableCardField<T> extends StatelessWidget {
  const _AppTableCardField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        child,
      ],
    );
  }
}
