import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

class Books extends Table {
  TextColumn get id => text()(); // SHA-256 content hash
  TextColumn get title => text()();
  TextColumn get authors => text().withDefault(const Constant(''))();
  TextColumn get series => text().nullable()();
  RealColumn get seriesIndex => real().nullable()();
  TextColumn get format => text()(); // epub | cbz | pdf
  TextColumn get filePath => text()();
  TextColumn get coverPath => text().nullable()();
  TextColumn get typographyProfileId => text().nullable()();
  DateTimeColumn get addedAt => dateTime()();
  DateTimeColumn get lastOpenedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ReadingStates extends Table {
  TextColumn get bookId => text().references(Books, #id, onDelete: KeyAction.cascade)();
  TextColumn get locatorJson => text()(); // Readium Locator / PDF position JSON
  RealColumn get progression => real().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {bookId};
}

class Annotations extends Table {
  TextColumn get id => text()();
  TextColumn get bookId => text().references(Books, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => text()(); // highlight | bookmark
  TextColumn get locatorJson => text()();
  TextColumn get note => text().nullable()();
  IntColumn get colorArgb => integer().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()(); // Sync tombstone

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TypographyProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class OpdsCatalogs extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get baseUrl => text()();
  TextColumn get username => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [Books, ReadingStates, Annotations, TypographyProfiles, OpdsCatalogs],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'sun_reader'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(books, books.series);
            await m.addColumn(books, books.seriesIndex);
          }
        },
      );
}
