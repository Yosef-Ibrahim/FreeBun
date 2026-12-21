class_name BuildInfo
extends RefCounted

## What this build is, in one place.
##
## The values below are the source tree's own: a run from the editor, a headless
## test or a fresh clone says "dev" and never pretends otherwise.
## `tools/build_release.py` rewrites this file at export time with the version,
## the commit, the build date and the product key of the build it is about to
## write, then puts these dev values back. Nothing here is typed by hand twice,
## so the string a player reads can never drift from what was actually exported.
##
## Two separate identities, on purpose:
##   * the version string - semantic version, commit, build date. Human.
##   * the product key    - a stable fingerprint of the exact build. Quoted
##                          alone in a bug report, with no version attached.
##
## The key is not a licence: nothing asks a player to type it and nothing in the
## game is locked behind it.

const VERSION := "0.7.0"
const COMMIT := "dev"
const BUILT_AT := "unreleased"
const PRODUCT_KEY := "FB-DEV0-DEV0-DEV0"
const ENGINE := "4.7.2"

## True for a run out of the source tree, false for a stamped export.
static func is_dev() -> bool:
	return COMMIT == "dev"

## "v0.7.0 · e4ebc4a · 2026-12-21" - the quiet line under the menu and on the
## run summary's foot.
static func stamp() -> String:
	return "v%s · %s · %s" % [VERSION, COMMIT, BUILT_AT]

## The key on its own, so a report can quote it without the version string.
static func key() -> String:
	return PRODUCT_KEY

## The line the log opens with, and the one a bug report is answered from.
static func log_header() -> String:
	return "FreeBun %s (%s) built %s · engine %s · key %s" % [
		VERSION, COMMIT, BUILT_AT, ENGINE, PRODUCT_KEY]
