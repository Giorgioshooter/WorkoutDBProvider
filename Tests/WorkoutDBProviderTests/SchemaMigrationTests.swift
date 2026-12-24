import XCTest
import SQLite3
@testable import WorkoutDBProvider

final class SchemaMigrationTests: XCTestCase {

    private var path: String!

    override func setUp() {
        path = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".sqlite").path
    }

    override func tearDown() {
        try? FileManager.default.removeItem(atPath: path)
    }

    /// The schema as it shipped before migrations: no finished_at, user_version 0.
    private func makeVersion0Database(workoutDate: Double) {
        var db: OpaquePointer?
        sqlite3_open(path, &db)
        sqlite3_exec(db, """
            CREATE TABLE workout (id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, date REAL NOT NULL);
            INSERT INTO workout VALUES ('old', 'Push', \(workoutDate));
            """, nil, nil, nil)
        sqlite3_close(db)
    }

    func testFreshDatabaseIsAtVersion1() throws {
        let repo = try SQLiteEntityRepo(path: path)

        XCTAssertEqual(try repo.schemaVersion(), 1)
    }

    func testExistingWorkoutsAreBackfilledAsFinishedAtTheirDate() throws {
        makeVersion0Database(workoutDate: 1000)

        let workout = try SQLiteEntityRepo(path: path).fetchWorkoutById(id: "old")

        XCTAssertEqual(workout.workoutDescription, "Push")
        XCTAssertEqual(workout.finishedAt, Date(timeIntervalSince1970: 1000))
    }

    func testReopeningAMigratedDatabaseDoesNotMigrateAgain() throws {
        makeVersion0Database(workoutDate: 1000)
        _ = try SQLiteEntityRepo(path: path)

        let reopened = try SQLiteEntityRepo(path: path)

        XCTAssertEqual(try reopened.schemaVersion(), 1)
        XCTAssertEqual(try reopened.fetchWorkouts().count, 1)
    }

    func testNewWorkoutIsInProgress() throws {
        let repo = try SQLiteEntityRepo(path: path)

        try repo.addWorkout(workoutEntity: WorkoutEntity(id: "", workoutDescription: "Legs", workoutDate: Date()))

        XCTAssertNil(try repo.fetchWorkouts().first?.finishedAt)
    }
}
