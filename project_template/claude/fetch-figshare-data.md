# Fetching data from the SciLifeLab Data Repository (Figshare) into data/

Part of the dltemplates project `CLAUDE.md`, loaded on demand: clone dltemplates into a scratch directory and read this file only when the task calls for it.

Use this guide when the supervisor says the data is in a SciLifeLab Data Repository item (a DOI `10.17044/scilifelab.<id>`), or hands over a link like `https://figshare.com/s/<token>`.
For pipeline output on a cluster or on this machine, use `fetch-pipeline-output.md` instead.
Everything there about Parquet, `.gitignore` and the `make` ordering bug applies here too.

## Two situations

| Situation | What the student has | How files are found |
|---|---|---|
| Item under embargo or in review | A private link `https://figshare.com/s/<token>` and the id tables from the supervisor | The id tables |
| Item published | The DOI | The Figshare API |

## Embargoed items: why the link alone is not enough

A private link opens a JavaScript page, and the API shows no file list for an embargoed item (checked 2026-12-21): the `files` key is missing and the `/files` endpoint returns `[]`.
Claude therefore cannot list the files from the link.
Files can only be downloaded by numeric file id, from `ndownloader.figshare.com`, with the token appended.
The supervisor makes the ids available, so ask the student for them before anything else.

The supervisor keeps, in a private Git repository that students are invited to:

- One id table per item, named `<description>.<item id>.tsv`, with the columns `item`, `name`, `id`, `size`, `md5` and `status`.
- `private_links.tsv`, with the columns `item` and `private_link`.

Ask the student to clone that repository next to the project directory (not inside it) and tell Claude which subfolder holds the tables of this project.
The private links stay out of the project repository: if the project is made public, the link would be public too.
Never copy the tables or the links into the project, and never print a token in chat.
If the student has only a link and no tables, stop and ask the supervisor for the tables.
Don't try to scrape the link page, and don't use the `figshare.com/ndownloader/...` host: it answers with a bot-protection challenge.

### Steps

1. Copy `<tmpdir>/R/figshare_fetch.sh` into `scripts/` (don't overwrite an edited copy).
   It takes `ITEM NAME OUT`, reads the id and md5 from the item's table, downloads through the private link, checks the md5 and removes the file if it differs.
   It needs `FIGSHARE_DIR`, the folder with the tables and `private_links.tsv`.
2. Read the id tables of the items the supervisor named.
   Every item has a `README.txt`, a `MANIFEST.txt` and an `md5sums.txt`.
   Download each README into a scratch directory, not into `data/`, and read it: it says what each file contains and how the files relate.
   ```
   FIGSHARE_DIR=<folder> scripts/figshare_fetch.sh <item id> README.txt <scratch>/README.<item id>.txt
   ```
3. Choose the files.
   List the names in the table and pair each `X.tsv.gz` with `X.parquet`.
   Show the student the list, say which tables have both forms, and recommend Parquet (smaller and faster; see "Working with Parquet tables in R" in the project `CLAUDE.md`).
   Ask which they want and wait for the answer.
   If they choose TSV, the analysis must use `read_tsv()`, which loads whole tables into memory; say so.
   Fetch only what the analysis needs: some items hold files of several GB.
   Give each large file's size from the table before fetching it.
4. Write the rules in `data/Makefile`, one per file or group of files:
   ```makefile
   FIGSHARE_DIR ?= $(abspath ../..)/data_repositories/<subfolder>
   FETCH         = ../scripts/figshare_fetch.sh
   ITEM_COUNTS   = 12345678
   export FIGSHARE_DIR

   .PHONY: all counts

   all: counts

   counts: counts.parquet taxonomy.parquet

   counts.parquet taxonomy.parquet:
   	$(FETCH) $(ITEM_COUNTS) $@ $@
   ```
   The default `FIGSHARE_DIR` assumes the Git repository is cloned next to the project directory (`data/` is two levels below that directory's parent).
   If it lives elsewhere, set `FIGSHARE_DIR` in the shell.
   A file inside an archive (a `.tar`) is fetched whole and unpacked with `tar -xOf <archive> <path> > $@`.
5. Test with one small file first, then fetch the rest.
   An `md5 mismatch` error means a corrupt download or a stale id table: a replaced file gets a new id, so ask the supervisor for a fresh table.
6. Keep the fetched files out of Git as in step 6 of `fetch-pipeline-output.md` (`data/*` ignored except `data/Makefile` and the other tracked scaffolding).

## Published items

A published item (reviewed, with a DOI) can still have its files under embargo.
Its DOI then resolves to a page without files, and the article JSON (`https://api.figshare.com/v2/articles/<item id>`) has `is_embargoed: true`, an `embargo_type` of `file`, and an empty `files` list.
In that state the private link and the id tables stay necessary.
Checked on 2026-12-22 for the six items of the LMO collection: all were published and all had `files` empty.

Once `is_embargoed` is `false`, `files` should list `name`, `size`, `computed_md5` and `download_url` for each file.
This has not been seen on one of these items: look at the real JSON first, and build the rules from it.
Replace the `$(FETCH)` calls with a `curl -L` of the `download_url` plus an md5 check, drop `FIGSHARE_DIR`, and say in `docs/` which DOI the data comes from.
This step is the one that makes the project reproducible for anyone, so do it before the repository is made public.
If an item is still embargoed when the project goes public, the Makefile must not contain the private link.

## Keep requests light

Send one request per file, with a generic `User-Agent` and no personal details.
Don't repeat a download that already passed its md5 check: `make` skips files that exist.
