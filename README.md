# yamlcheck-cli

A small bash linter that walks a checkout and reports structural problems in
every `.yml` and `.yaml` file it finds. It does not build a full YAML tree; it
checks the things that usually break a deploy: tabs used as indentation, stray
trailing spaces, odd indent widths, duplicate keys at one level, and files that
stop without a final newline.

## Quick start

```sh
git clone https://github.com/inny3405/yamlcheck-cli
cd yamlcheck-cli
bin/yamlcheck
```

With no arguments the whole checkout is scanned. Pass paths to narrow the scope:

```sh
bin/yamlcheck config/ deploy/prod.yaml
```

## Options

| Flag | Argument | Default | What it does |
| --- | --- | --- | --- |
| `--config` | file | `config/yamlcheck.json` | rule switches and indent width |
| `--json` | none | off | print one JSON object instead of text lines |
| `--quiet` | none | off | drop the summary line on stderr |
| `--help` | none | off | print usage and exit 0 |

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | nothing to report |
| 1 | findings were printed |
| 2 | bad usage or an unreadable target |

## Sample run

```console
$ bin/yamlcheck deploy/
deploy/app.yaml:7: line ends with whitespace [trailing_whitespace]
deploy/app.yaml:11: key 'ports' repeats at indent 2 [duplicate_key]
yamlcheck: 4 file(s), 2 finding(s)
$ echo $?
1
```

## Rules

Every rule can be switched off in the config file:

```json
{"rules": {"tabs": true, "indent_multiple": 2, "duplicate_keys": true}}
```

`indent_multiple` is a number rather than a switch, so `1` accepts any width.
Directories named `.git`, `vendor`, and `node_modules` are skipped while
scanning. Python 3 is only used to read the config file; without it the
built-in defaults stay in place and the tool keeps working.

## Tests

```sh
bash tests/run_tests.sh
```
