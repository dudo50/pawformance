#!/usr/bin/env python3
"""Compiles a String Catalog (.xcstrings) into the .lproj folders an app bundle loads, without Xcode.

For every language it writes <lang>.lproj/Localizable.strings and, for plural strings,
Localizable.stringsdict, into the given Resources folder. It prints the languages, space-separated,
for Info.plist's CFBundleLocalizations.

    compile-strings.py Resources/Localizable.xcstrings dist/Pawformance.app/Contents/Resources
"""
import json
import os
import plistlib
import re
import sys

FORMAT = re.compile(r"%(?:\d+\$)?(lld|ld|d|llu|lu|u|lf|f|@)")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    catalog_path, resources = sys.argv[1], sys.argv[2]
    with open(catalog_path, encoding="utf-8") as f:
        catalog = json.load(f)

    source = catalog.get("sourceLanguage", "en")
    languages = {source}
    strings, plurals = {}, {}  # language -> {key: value}
    for key, entry in catalog["strings"].items():
        if not key or entry.get("shouldTranslate") is False:
            continue
        for language, localization in entry.get("localizations", {}).items():
            languages.add(language)
            if "stringUnit" in localization:
                strings.setdefault(language, {})[key] = localization["stringUnit"]["value"]
            elif "plural" in localization.get("variations", {}):
                forms = {form: v["stringUnit"]["value"]
                         for form, v in localization["variations"]["plural"].items()}
                number = FORMAT.search(key)
                plurals.setdefault(language, {})[key] = {
                    "NSStringLocalizedFormatKey": "%#@count@",
                    "count": {
                        "NSStringFormatSpecTypeKey": "NSStringPluralRuleType",
                        "NSStringFormatValueTypeKey": number.group(1) if number else "lld",
                        **forms,
                    },
                }

    for language in sorted(languages):
        folder = os.path.join(resources, f"{language}.lproj")
        os.makedirs(folder, exist_ok=True)
        # Binary property lists: what Xcode itself produces, and no escaping to get wrong.
        with open(os.path.join(folder, "Localizable.strings"), "wb") as f:
            plistlib.dump(strings.get(language, {}), f, fmt=plistlib.FMT_BINARY)
        if language in plurals:
            with open(os.path.join(folder, "Localizable.stringsdict"), "wb") as f:
                plistlib.dump(plurals[language], f, fmt=plistlib.FMT_BINARY)
    print(" ".join(sorted(languages)))


if __name__ == "__main__":
    main()
