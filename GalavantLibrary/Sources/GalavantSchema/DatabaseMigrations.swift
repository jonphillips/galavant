import SQLiteData

/// Galavant's append-only migration registry. Keep migration bodies and their registration order stable.
public enum GalavantDatabaseMigrations {
  public static func makeMigrator() -> DatabaseMigrator {
    var migrator = DatabaseMigrator()
    GalavantDatabaseMigrationRegistrationsA.register1(into: &migrator)
    GalavantDatabaseMigrationRegistrationsA.register2(into: &migrator)
    GalavantDatabaseMigrationRegistrationsB.register1(into: &migrator)
    GalavantDatabaseMigrationRegistrationsB.register2(into: &migrator)
    GalavantDatabaseMigrationRegistrationsB.register3(into: &migrator)
    GalavantDatabaseMigrationRegistrationsC.register1(into: &migrator)
    GalavantDatabaseMigrationRegistrationsC.register2(into: &migrator)
    GalavantDatabaseMigrationRegistrationsC.register3(into: &migrator)
    GalavantDatabaseMigrationRegistrationsC.register4(into: &migrator)
    GalavantDatabaseMigrationRegistrationsC.register5(into: &migrator)
    GalavantDatabaseMigrationRegistrationsC.register6(into: &migrator)
    GalavantDatabaseMigrationRegistrationsC.register7(into: &migrator)
    return migrator
  }

  public static var schemaVersion: Int { makeMigrator().migrations.count }
}
