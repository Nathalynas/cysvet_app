part of 'visit_report_page.dart';

/// PDF do relatório técnico, desenhado a partir dos mesmos dados
/// ([_VisitReportData]) e das mesmas medidas da tela de detalhes da visita.
///
/// A página é A4 e todas as medidas da tela (documento de 840 de largura) são
/// reduzidas na mesma proporção, então o layout é o mesmo, só em escala.
Future<Uint8List> buildVisitReportPdf(
  VisitReportRouteData route, {
  String? companyName,
  String? currentUserName,
}) {
  return _buildVisitReportPdf(
    _VisitReportData.fromVisit(
      visit: route.visit,
      propertyName: route.propertyName,
      property: route.property,
      companyName: companyName,
      currentUserName: currentUserName,
    ),
  );
}

/// Converte uma medida da tela para o PDF em A4.
double _u(num value) =>
    value * PdfPageFormat.a4.width / _ReportTokens.documentWidth;

Future<Uint8List> _buildVisitReportPdf(_VisitReportData data) async {
  final fonts = await _PdfFonts.load();
  final palette = _PdfPalette(AppTheme.lightColorScheme);
  final logoBytes = await rootBundle.load(AppAssets.companyLogo);
  final builder = _VisitReportPdfBuilder(
    fonts: fonts,
    palette: palette,
    logo: pw.MemoryImage(logoBytes.buffer.asUint8List()),
  );

  final document = pw.Document(
    title: 'Relatório Técnico de Visita',
    author: data.companyName,
  );
  document.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4.copyWith(
          marginLeft: _u(_ReportTokens.documentPadding),
          marginRight: _u(_ReportTokens.documentPadding),
          marginTop: _u(_ReportTokens.documentPadding),
          marginBottom: _u(_ReportTokens.documentPadding),
        ),
        theme: pw.ThemeData.withFont(
          base: fonts.regular,
          bold: fonts.bold,
          italic: fonts.italic,
        ),
        buildBackground: (_) => pw.FullPage(
          ignoreMargins: true,
          child: pw.Container(color: palette.surface),
        ),
      ),
      build: (_) => builder.build(data),
    ),
  );

  return document.save();
}

class _PdfFonts {
  const _PdfFonts({
    required this.regular,
    required this.semiBold,
    required this.bold,
    required this.extraBold,
    required this.black,
    required this.italic,
    required this.icons,
  });

  final pw.Font regular;
  final pw.Font semiBold;
  final pw.Font bold;
  final pw.Font extraBold;
  final pw.Font black;
  final pw.Font italic;
  final pw.Font icons;

  pw.Font weight(int value) => switch (value) {
    >= 900 => black,
    >= 800 => extraBold,
    >= 700 => bold,
    >= 600 => semiBold,
    _ => regular,
  };

  /// Inter (a fonte do app) e os ícones vêm dos assets: o PDF sai igual com
  /// ou sem internet, e aceita qualquer caractere digitado nas observações.
  static Future<_PdfFonts> load() async {
    Future<pw.Font> asset(String name) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/$name.ttf'));

    final fonts = await Future.wait([
      asset('Inter-Regular'),
      asset('Inter-SemiBold'),
      asset('Inter-Bold'),
      asset('Inter-ExtraBold'),
      asset('Inter-Black'),
      asset('Inter-Italic'),
      asset('MaterialIcons-Regular'),
    ]);
    return _PdfFonts(
      regular: fonts[0],
      semiBold: fonts[1],
      bold: fonts[2],
      extraBold: fonts[3],
      black: fonts[4],
      italic: fonts[5],
      icons: fonts[6],
    );
  }
}

/// Cores do tema claro, com as transparências da tela já misturadas ao fundo
/// do documento (o PDF não depende do tema escuro do aparelho).
class _PdfPalette {
  _PdfPalette(ColorScheme scheme)
    : primary = _pdfColor(scheme.primary),
      onSurface = _pdfColor(scheme.onSurface),
      onSurfaceVariant = _pdfColor(scheme.onSurfaceVariant),
      surface = _pdfColor(scheme.surface),
      cardBorder = _blend(scheme.outline, 0.55, scheme.surface),
      rowDivider = _blend(scheme.outline, 0.26, scheme.surface),
      stripe = _blend(scheme.surfaceContainerHighest, 0.28, scheme.surface);

  final PdfColor primary;
  final PdfColor onSurface;
  final PdfColor onSurfaceVariant;
  final PdfColor surface;
  final PdfColor cardBorder;
  final PdfColor rowDivider;
  final PdfColor stripe;

  static PdfColor _pdfColor(Color color) => PdfColor.fromInt(color.toARGB32());

  static PdfColor _blend(Color color, double alpha, Color background) {
    return _pdfColor(
      Color.alphaBlend(color.withValues(alpha: alpha), background),
    );
  }
}

/// Códigos dos ícones da tela na fonte Material Icons do Google.
abstract final class _PdfIcons {
  static const eventAvailable = 0xe614;
  static const chatBubbleOutline = 0xe0cb;
}

class _PdfColumn<T> {
  const _PdfColumn({
    required this.label,
    required this.cell,
    this.flex = 1,
    this.alignment = pw.Alignment.center,
  });

  final String label;
  final int flex;
  final pw.Alignment alignment;
  final pw.Widget Function(T item) cell;
}

class _VisitReportPdfBuilder {
  _VisitReportPdfBuilder({
    required this.fonts,
    required this.palette,
    required this.logo,
  });

  final _PdfFonts fonts;
  final _PdfPalette palette;
  final pw.ImageProvider logo;

  static const _cardRadius = 18.0;
  static const _tableRadius = 18.0;

  List<pw.Widget> build(_VisitReportData data) {
    return [
      _header(data),
      pw.SizedBox(height: _u(28)),
      _stats(data.stats),
      pw.SizedBox(height: _u(30)),
      _nextSteps(data.nextSteps),
      pw.SizedBox(height: _u(24)),
      _sectionTitle('Procedimentos Realizados'),
      pw.SizedBox(height: _u(12)),
      ..._table<_ProcedureReportRow>(
        rows: data.procedures,
        emptyMessage: 'Nenhum procedimento informado para esta visita.',
        columns: [
          _PdfColumn(
            label: 'Procedimento',
            flex: 3,
            alignment: pw.Alignment.centerLeft,
            cell: (item) => _strong(item.procedure),
          ),
          _PdfColumn(
            label: 'Quant.',
            cell: (item) =>
                _strong(item.quantity, textAlign: pw.TextAlign.center),
          ),
          _PdfColumn(
            label: 'Observação',
            flex: 3,
            cell: (item) => _cellText(item.observation),
          ),
          _PdfColumn(
            label: 'Resultado',
            flex: 2,
            cell: (item) => _strong(
              item.result,
              color: item.highlightResult ? palette.primary : null,
            ),
          ),
        ],
      ),
      pw.SizedBox(height: _u(24)),
      _sectionTitle('Animais Confirmados na Visita'),
      pw.SizedBox(height: _u(12)),
      ..._table<_ConfirmedAnimalReportRow>(
        rows: data.animals,
        emptyMessage: 'Nenhum animal confirmado nesta visita.',
        columns: [
          _PdfColumn(
            label: 'Identificação',
            flex: 2,
            alignment: pw.Alignment.centerLeft,
            cell: (item) => _strong(item.identification),
          ),
          _PdfColumn(
            label: 'Categoria',
            flex: 2,
            cell: (item) => _cellText(item.category),
          ),
          _PdfColumn(label: 'Lote', cell: (item) => _cellText(item.lot)),
          _PdfColumn(
            label: 'Status',
            flex: 2,
            cell: (item) => _cellText(item.status),
          ),
          _PdfColumn(
            label: 'Resultado',
            flex: 2,
            cell: (item) => _strong(
              item.result,
              color: item.highlightResult ? palette.primary : null,
            ),
          ),
          _PdfColumn(
            label: 'Observação',
            flex: 3,
            cell: (item) => _cellText(item.observation),
          ),
        ],
      ),
      pw.SizedBox(height: _u(24)),
      _observations(data.observations),
      pw.SizedBox(height: _u(30)),
      _footer(data),
    ];
  }

  pw.TextStyle _style(
    double size, {
    int weight = 400,
    PdfColor? color,
    double? height,
    bool italic = false,
  }) {
    final font = italic ? fonts.italic : fonts.weight(weight);
    // Altura de linha como na tela: o PDF só soma o espaço além da fonte.
    final lineSpacing = height == null ? null : (size * (height - 1.21));
    return pw.TextStyle(
      font: font,
      fontSize: size,
      color: color ?? palette.onSurface,
      lineSpacing: lineSpacing == null || lineSpacing < 0 ? null : lineSpacing,
    );
  }

  pw.Widget _header(_VisitReportData data) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Relatório Técnico de Visita',
                style: _style(
                  _u(28),
                  weight: 900,
                  color: palette.primary,
                  height: _u(1.1),
                ),
              ),
              pw.SizedBox(height: _u(14)),
              pw.Text(
                data.propertyName,
                style: _style(
                  _u(22),
                  weight: 800,
                  color: palette.primary,
                  height: _u(1.15),
                ),
              ),
              pw.SizedBox(height: _u(6)),
              _metaLine('Data da visita', data.visitDate),
              if (data.responsible != null)
                _metaLine('Responsável', data.responsible!),
            ],
          ),
        ),
        pw.SizedBox(width: _u(18)),
        pw.Padding(
          padding: pw.EdgeInsets.only(top: _u(2)),
          child: pw.Image(
            logo,
            width: _u(_ReportTokens.headerLogoWidth),
            fit: pw.BoxFit.contain,
          ),
        ),
      ],
    );
  }

  pw.Widget _metaLine(String label, String value) {
    return pw.Padding(
      padding: pw.EdgeInsets.only(top: _u(4)),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: '$label: ',
              style: _style(_u(14), weight: 800, color: palette.primary),
            ),
            pw.TextSpan(
              text: value,
              style: _style(
                _u(14),
                weight: 600,
                color: palette.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _stats(List<_ReportStat> stats) {
    return pw.Row(
      children: [
        for (var index = 0; index < stats.length; index++) ...[
          pw.Container(
            width: _u(_ReportTokens.summaryCardWidth),
            height: _u(68) + 32,
            padding: pw.EdgeInsets.symmetric(
              horizontal: _u(10),
              vertical: _u(16),
            ),
            decoration: _cardDecoration(16),
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  child: pw.Text(
                    stats[index].label,
                    maxLines: 1,
                    style: _style(
                      _u(14),
                      weight: 600,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ),
                pw.SizedBox(height: _u(10)),
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  child: pw.Text(
                    stats[index].value,
                    maxLines: 1,
                    style: _style(_u(24), weight: 900, color: palette.primary),
                  ),
                ),
              ],
            ),
          ),
          if (index < stats.length - 1)
            pw.SizedBox(width: _u(_ReportTokens.summaryCardGap)),
        ],
      ],
    );
  }

  pw.BoxDecoration _cardDecoration(double radius) {
    return pw.BoxDecoration(
      color: palette.surface,
      borderRadius: pw.BorderRadius.circular(_u(radius)),
      border: pw.Border.all(color: palette.cardBorder, width: _u(1)),
    );
  }

  pw.Widget _card(pw.Widget child) {
    return pw.Container(
      width: double.infinity,
      padding: pw.EdgeInsets.all(_u(20)),
      decoration: _cardDecoration(_cardRadius),
      child: child,
    );
  }

  pw.Widget _sectionTitle(String title, {int? icon}) {
    return pw.Row(
      children: [
        if (icon != null) ...[
          pw.Text(
            String.fromCharCode(icon),
            style: pw.TextStyle(
              font: fonts.icons,
              fontSize: _u(24),
              color: palette.primary,
            ),
          ),
          pw.SizedBox(width: _u(12)),
        ],
        pw.Expanded(
          child: pw.Text(
            title,
            style: _style(_u(16), weight: 900, color: palette.primary),
          ),
        ),
      ],
    );
  }

  pw.Widget _nextSteps(List<_NextStepRow> steps) {
    return _card(
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('Próximos Passos', icon: _PdfIcons.eventAvailable),
          pw.SizedBox(height: _u(16)),
          for (var index = 0; index < steps.length; index++) ...[
            pw.RichText(
              text: pw.TextSpan(
                children: [
                  pw.TextSpan(
                    text: '${steps[index].dateLabel} - ',
                    style: _style(_u(14), weight: 800),
                  ),
                  pw.TextSpan(
                    text: steps[index].description,
                    style: _style(
                      _u(14),
                      color: palette.onSurfaceVariant,
                      height: _u(1.35),
                    ),
                  ),
                ],
              ),
            ),
            if (index < steps.length - 1) pw.SizedBox(height: _u(12)),
          ],
          if (steps.isEmpty)
            pw.Text(
              'Nenhum próximo passo informado.',
              style: _style(_u(14), color: palette.onSurfaceVariant),
            ),
        ],
      ),
    );
  }

  pw.Widget _observations(String observations) {
    return _card(
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('Observações', icon: _PdfIcons.chatBubbleOutline),
          pw.SizedBox(height: _u(16)),
          pw.Container(
            padding: pw.EdgeInsets.only(left: _u(22)),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                left: pw.BorderSide(color: palette.primary, width: _u(4)),
              ),
            ),
            child: pw.Text(
              observations,
              style: _style(_u(16), height: _u(1.55), italic: true),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _footer(_VisitReportData data) {
    final small = _style(_u(12), color: palette.onSurfaceVariant);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Divider(color: palette.primary, thickness: _u(1.2), height: _u(16)),
        pw.SizedBox(height: _u(18)),
        pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                data.reportCreator,
                maxLines: 2,
                textAlign: pw.TextAlign.left,
                style: _style(
                  _u(12),
                  weight: 700,
                  color: palette.onSurfaceVariant,
                ),
              ),
            ),
            pw.SizedBox(width: _u(12)),
            pw.Expanded(
              flex: 2,
              child: pw.Text(
                data.companyName,
                maxLines: 2,
                textAlign: pw.TextAlign.center,
                style: _style(_u(12), weight: 900, color: palette.primary),
              ),
            ),
            pw.SizedBox(width: _u(12)),
            pw.Expanded(
              child: pw.Text(
                'Relatório gerado em ${data.generatedAt}',
                maxLines: 2,
                textAlign: pw.TextAlign.right,
                style: small,
              ),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _strong(String value, {PdfColor? color, pw.TextAlign? textAlign}) {
    return pw.Text(
      value,
      maxLines: 3,
      textAlign: textAlign,
      style: _style(_u(14), weight: 800, color: color),
    );
  }

  pw.Widget _cellText(String value) {
    return pw.Text(value, maxLines: 3, style: _style(_u(14)));
  }

  /// Tabela como o [AppTable] da tela: cabeçalho, linhas zebradas e moldura
  /// arredondada. Cada linha é um item separado para o PDF poder quebrar a
  /// tabela entre páginas.
  List<pw.Widget> _table<T>({
    required List<T> rows,
    required List<_PdfColumn<T>> columns,
    required String emptyMessage,
  }) {
    pw.Widget rowContent({required bool header, T? item}) {
      return pw.Padding(
        padding: pw.EdgeInsets.symmetric(
          horizontal: _u(18),
          vertical: _u(header ? 15 : 16),
        ),
        child: pw.Row(
          children: [
            for (var index = 0; index < columns.length; index++) ...[
              pw.Expanded(
                flex: columns[index].flex,
                child: pw.Align(
                  alignment: header
                      ? pw.Alignment.center
                      : columns[index].alignment,
                  child: header
                      ? pw.Text(
                          columns[index].label,
                          maxLines: 2,
                          textAlign: pw.TextAlign.center,
                          style: _style(
                            _u(14),
                            weight: 800,
                            color: palette.onSurfaceVariant,
                            height: _u(1.18),
                          ),
                        )
                      : columns[index].cell(item as T),
                ),
              ),
              if (index < columns.length - 1) pw.SizedBox(width: _u(14)),
            ],
          ],
        ),
      );
    }

    final widgets = <pw.Widget>[
      _framedRow(
        rowContent(header: true),
        first: true,
        last: false,
        fill: palette.surface,
      ),
    ];

    if (rows.isEmpty) {
      widgets.add(
        _framedRow(
          pw.Padding(
            padding: pw.EdgeInsets.all(_u(24)),
            child: pw.Center(
              child: pw.Text(
                emptyMessage,
                textAlign: pw.TextAlign.center,
                style: _style(_u(14), color: palette.onSurfaceVariant),
              ),
            ),
          ),
          first: false,
          last: true,
          fill: palette.surface,
        ),
      );
      return widgets;
    }

    for (var index = 0; index < rows.length; index++) {
      widgets.add(
        _framedRow(
          rowContent(header: false, item: rows[index]),
          first: false,
          last: index == rows.length - 1,
          fill: index.isEven ? palette.surface : palette.stripe,
          divider: true,
        ),
      );
    }
    return widgets;
  }

  /// Desenha a parte da moldura que cabe nesta linha: cantos de cima na
  /// primeira, cantos de baixo na última e só as laterais no meio.
  pw.Widget _framedRow(
    pw.Widget child, {
    required bool first,
    required bool last,
    required PdfColor fill,
    bool divider = false,
  }) {
    return pw.CustomPaint(
      painter: (canvas, size) {
        final radius = _u(_tableRadius);
        final inset = _u(0.5);
        // A origem do PDF fica embaixo, à esquerda.
        final extendBelow = last ? 0.0 : radius;
        final extendAbove = first ? 0.0 : radius;

        void frame() => canvas.drawRRect(
          inset,
          -extendBelow + inset,
          size.x - inset * 2,
          size.y + extendBelow + extendAbove - inset * 2,
          radius,
          radius,
        );

        canvas
          ..saveContext()
          ..drawRect(0, 0, size.x, size.y)
          ..clipPath();
        frame();
        canvas
          ..setFillColor(fill)
          ..fillPath();
        if (divider) {
          canvas
            ..setStrokeColor(palette.rowDivider)
            ..setLineWidth(_u(1))
            ..drawLine(0, size.y - inset, size.x, size.y - inset)
            ..strokePath();
        }
        frame();
        canvas
          ..setStrokeColor(palette.cardBorder)
          ..setLineWidth(_u(1))
          ..strokePath()
          ..restoreContext();
      },
      child: child,
    );
  }
}
