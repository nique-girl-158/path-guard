# path-guard

PATH Guard cleans duplicate PATH entries and prints a warning for directories that do not exist. It reads a small TOML config and can be loaded from your shell profile.

Run the checker directly:

```sh
bash bin/path-guard --check
```

Apply the cleaned PATH in the current shell:

```sh
eval "$(bash bin/path-guard --export)"
```

Tests use plain bash:

```sh
bash tests/test_path_guard.sh
```

The `.profile` snippet shows one way to load it at login.
