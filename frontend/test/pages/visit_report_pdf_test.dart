import 'package:cysvet_app/models/visit_summary_model.dart';
import 'package:cysvet_app/pages/visits/visit_report_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

VisitReportRouteData visitWithAnimals(int count) {
  final date = DateTime(2026, 11, 20);
  return VisitReportRouteData(
    propertyName: 'Sítio Boa Vista',
    visit: VisitSummaryModel(
      id: 7,
      dataVisita: date,
      nomeUsuario: 'Dra. Nathaly',
      observacoes: 'Manter dieta de transição e reavaliar as vazias em 30 dias.',
      animais: [
        for (var i = 0; i < count; i++)
          VisitAnimalEntryModel(
            animalId: i + 1,
            animalCodigo: '${100 + i}',
            animalCategoria: i.isEven ? 'Vaca' : 'Novilha',
            situacaoProdutiva: i.isEven ? 'Lactante' : null,
            situacaoReprodutiva: i % 3 == 0 ? 'Prenha' : 'Vazia',
            diasPrenhez: i % 3 == 0 ? 60 + i : null,
            dataUltimaIa: date.subtract(Duration(days: 60 + i)),
            previsaoParto: i % 3 == 0 ? date.add(Duration(days: 200 + i)) : null,
          ),
      ],
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('gera o PDF do relatório da visita', () async {
    final bytes = await buildVisitReportPdf(
      visitWithAnimals(3),
      companyName: 'Cysvet',
    );

    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  test('tabelas longas quebram em várias páginas', () async {
    final bytes = await buildVisitReportPdf(
      visitWithAnimals(80),
      companyName: 'Cysvet',
    );
    final pages = RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(bytes));

    expect(pages.length, greaterThan(1));
  });
}
