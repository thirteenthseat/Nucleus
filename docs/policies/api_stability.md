# API, versions and deprecation

Nucleus is **pre-1.0**: public contracts may change, never by accident. A game pins the version or
the commit it uses, and keeps its own version number.

## What is public

- `Nucleus*` classes, their documented methods, signals and exported properties.
- The names of the six Autoloads: `NucleusApp`, `NucleusSettings`, `NucleusInput`, `NucleusAudio`,
  `NucleusSave`, `NucleusSceneFlow`. An optional module never becomes one.
- Settings and save formats, and the script and scene paths that games write in their files.

Not public: names that begin with `_`, children inside a scene, tests, CI scripts, examples.

## Version

`VERSION`, `addons/nucleus/VERSION` and `plugin.cfg` say the same semantic version; the tag is
`v<VERSION>`.

| Change | Before 1.0 | From 1.0 |
| --- | --- | --- |
| Fix without a change of contract | PATCH | PATCH |
| New public API | MINOR | MINOR |
| Rename, removal, another meaning or format, another Autoload, a newer Godot line | MINOR, with migration notes | MAJOR |

Private code, tests and documents do not move the version by themselves.

## To change or remove something public

1. Look for its use in source, examples, tests and the games you can see.
2. Write the replacement in [the migration guide](../guides/addon_migration.md).
3. Keep the old way for one MINOR when it is practical; from 1.0, until the next MAJOR. Security,
   loss of data and engine changes may not wait.
4. What is saved on disk needs a migration, not only an alias.

1.0 comes after several real games have used the baseline without friction, not with a feature count.
