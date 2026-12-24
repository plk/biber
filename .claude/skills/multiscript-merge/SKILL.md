---
name: multiscript-merge
description: Merging biber's dev or master branch into the multiscript branch (biber 4.0), and porting fixes between them. Explains how multiscript stores fields, lists, names and annotations per form and language, and how to translate dev code to it.
---

# Merging dev/master into biber multiscript

`multiscript` (biber 4.0) is a superset of `dev`/`master` (biber 2.x). Every
dev feature should exist on multiscript, but most fields, lists and names can
also have alternates per **form** (`msform`: `default`, `transliteration`,
`translation`, ...) and **language** (`mslang`, a lowercase BCP47 tag like
`en-us`, `ru-latn`). Code that reads or writes entry data takes these two
extra values.

`master` is `dev` minus the newest unreleased commits, so merge from `dev`
unless you're told otherwise. Ignore `origin/ms`, which is an abandoned 2015
branch.

## biblatex pairing: never mix

| | dev/master | multiscript |
|---|---|---|
| biber `$VERSION` (Config.pm) | 2.x | 4.0 |
| `$BCF_VERSION` / `$BBL_VERSION` (Constants.pm) | 3.11 / 3.3 | 4.0 / 4.0 |
| biblatex | master (3.x) | biblatex `multiscript` branch (4.0) |

multiscript biber only works with the multiscript biblatex, whose `.bcf` and
`.bbl` are version 4.0. The biblatex repo has its own `multiscript-branch` skill
describing the biblatex side.

## Data model: what changed

- **Multiscript fields** are the ones in the datamodel's `multiscriptfields`
  (`$dm->is_multiscript($field)`). Other fields work as on dev.
- **Field values:** a multiscript field is stored as a `Biber::Entry::FieldValue`
  holding `{alternates}{<form>}{<lang>}`, not a plain value. Forms and languages
  are folded with `fc()`. The defaults are form `default` and the entry's
  `mslang` (`Biber::Config->get_mslang($citekey)`, falling back to the global
  `mslang` option).
- **Plain lists** are `Biber::Entry::List` objects (`get_items`, `nth_item`,
  `last_item`, `count`, `nth_mslang`, ...), not array refs. Code like
  `$be->get_field('location')->@*`, `$lf->[-1]` or `@$keywords` must use the
  List methods. `keywords` is a List too.
- **Name lists:** `Biber::Entry::Names` objects as on dev, but each multiscript
  alternate is a separate Names object, and names carry a per-item `mslang`
  (`nth_mslang`).
- **Name-list hashes** include form and language:
  `<namelist><form><lang>namehash`, e.g. `\strng{authordefaulten-usnamehash}`.

## API differences to translate when porting dev code

| dev | multiscript |
|---|---|
| `$be->get_field($f)` | `$be->get_field($f, $form, $lang)` (form/lang optional, defaults as above) |
| `$be->set_field($f, $v)` / `set_datafield($f, $v)` | `..., $v, $form, $lang)` |
| `$be->field_exists($f)` | `field_exists($f, $form, $lang)` |
| looping over one value | `$be->get_alternates_for_field($f)` returns `[{form, lang, val}, ...]`; loop over every alternate |
| `$be->{datafields}{$f}` | a `FieldValue` object for multiscript fields: use `get_field`/`get_datafield`, never the raw hash |
| `get_labelname_info` / `get_labeltitle_info` return a field name | return `[$field, $form, $lang]` |
| `Biber::Annotation->set_annotation($scope, $key, $field, $name, ...)` | `($scope, $key, $field, $form, $lang, $name, ...)` |
| `get_annotation`, `is_literal_annotation`, `get_annotations`, `get_annotation_names` | same, with `$form, $lang` after `$field` |
| `get_field_annotation($key, $field, $name)` | `($key, $field, $name, $form, $lang)` |
| `inherit_annotations($sk, $tk, $sf, $tf, $si, $ti)` | `($sk, $tk, $sf, $sform, $slang, $tf, $tform, $tlang, $si, $ti)` |
| `add_xdata_ref($field, ...)` | `add_xdata_ref($field, $form, $lang, ...)` |
| `LOCALE_MAP` values `de-DE`, `fr-FR` | lowercase `de`, `fr-fr`, because `mslang` keys are case-folded |
| (none) | `Biber::Config->get_mslang`/`set_mslang`, `$CONFIG->{state}{mslang}` |

When dev adds a new call to any of these, translate it. When dev changes logic
that handles one value, make the multiscript version handle every alternate,
usually through `get_alternates_for_field`. Pass form and language on to
`set_datafield` and to the annotation calls.

## Deliberate removals on multiscript

multiscript deliberately removed the `dot` and `bblxml` output formats (the
maintainer has confirmed this; don't port them): `Output/dot.pm`,
`Output/bblxml.pm`, `t/full-dot.t` and their test data, the `--dot-include`
option, and the bblxml schema code in `DataModel.pm`. When merging:

- Resolve the modify/delete conflicts on `Output/dot.pm` and `Output/bblxml.pm`
  by deleting them again (`git rm`).
- Drop dev additions that only serve them, such as `set_graph` calls for
  `output_format eq 'dot'`, the `dot`/`bblxml` entries in `bin/biber`'s
  `output_format` check, and documentation of those formats.

Git detects `t/tdata/full-dot.bcf` → `t/tdata/multiscript.bcf` as a rename,
so dev's edits to `full-dot.bcf` show up as conflicts in `multiscript.bcf`.
Keep the multiscript version.

## Merge checklist

1. **Versions:** keep 4.0 in `Config.pm` (`$VERSION`), `Constants.pm`
   (`$BCF_VERSION`, `$BBL_VERSION`), `doc/biber.tex` and the dist scripts.
2. **Test control files:** almost every `t/tdata/*.bcf` conflicts only on the
   `<bcf:controlfile version=... bltxversion=...>` line. Keep
   `version="4.0" bltxversion="4.0"` and take dev's other changes to the file.
3. **Code conflicts:** take dev's logic, then translate it with the table
   above. Common cases on the current branches:
   - dev's `inherited_value(...)` wrapper and `inherit_annotations` calls in
     crossref, xdata and set inheritance (Entry.pm): apply them per alternate,
     with form and language.
   - dev's `$secnum` argument to `getblxoption` (multiscript passes `undef`):
     use `$secnum`.
   - dev's `_labeltitle_string($citekey, $dlist)` helper: give it the label
     title's form and language.
   - dev's `my $dmh = ...` local versus multiscript's `$self->{dmh}`: either
     works; be consistent within a sub.
   - dev's granular per-item xdata references, annotation parsing fixes, and
     `parsename` location arguments (Text::BibTeX 1.00): keep them, and add
     form and language where multiscript needs them.
   - dev's copying of lists before changing them (`[ $lfield->@* ]`): use the
     List API for the copy.
4. **Code that merged cleanly:** dev code outside conflict markers may still
   assume single values or array-ref lists. Grep the merged tree for
   `->@*`, `->[`, `@\$`, `get_labelname_info`, `get_labeltitle_info`,
   `set_annotation`, `get_annotation`, `inherit_annotations`,
   `add_xdata_ref` and `{datafields}` in lib/ and check each use on
   multiscript fields.
5. **Dependencies:** dev requires Text::BibTeX 1.00 (Build.PL). Keep that; the
   multiscript branch predates it.
6. **Tests:** run the full suite
   (`cp data/biber-tool.conf lib/Biber/biber-tool.conf; BIBER_DEV_TESTS=1 prove -l -j8 t/; rm -f lib/Biber/biber-tool.conf`).
   New dev tests whose expected `.bbl` output was written for 2.x need the
   multiscript forms: per-form/lang name hashes, and `\name[<form>][<lang>]`
   and `\list[<form>][<lang>]` for alternates. Regenerate the expected output
   rather than copying dev's, and check it by hand. Make sure `t/multiscript.t`
   still passes.
