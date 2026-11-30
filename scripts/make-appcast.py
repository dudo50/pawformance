#!/usr/bin/env python3
"""Writes Sparkle's update feed (appcast.xml) for one release.

The release workflow uploads it next to the .dmg and .zip, and the app reads it from
https://github.com/dudo50/pawformance/releases/latest/download/appcast.xml, so the feed always
describes the newest release. The release notes are that version's CHANGELOG.md section.

    make-appcast.py --version 1.9.0 --build 123 --signature 'sparkle:edSignature="…" length="…"' \
        --changelog CHANGELOG.md > appcast.xml
"""
import argparse
import html
import re
import sys
from email.utils import formatdate

REPO = "https://github.com/dudo50/pawformance"


def changelog_section(path, version):
    lines, on = [], False
    for line in open(path, encoding="utf-8"):
        if re.match(r"^## \[" + re.escape(version) + r"\]", line):
            on = True
            continue
        if on and line.startswith("## ["):
            break
        if on:
            lines.append(line.rstrip("\n"))
    return lines


def inline(text):
    text = html.escape(text, quote=False)
    text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", text)
    text = re.sub(r"`(.+?)`", r"<code>\1</code>", text)
    return re.sub(r"\[(.+?)\]\((https?://[^)\s]+)\)", r'<a href="\2">\1</a>', text)


def to_html(lines):
    out, in_list = [], False
    for line in lines:
        if line.startswith("- "):
            if not in_list:
                out.append("<ul>")
                in_list = True
            out.append(f"<li>{inline(line[2:])}</li>")
            continue
        if in_list:
            out.append("</ul>")
            in_list = False
        if line.startswith("### "):
            out.append(f"<h3>{inline(line[4:])}</h3>")
        elif line.strip():
            out.append(f"<p>{inline(line)}</p>")
    if in_list:
        out.append("</ul>")
    return "\n".join(out)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--version", required=True, help="CFBundleShortVersionString, e.g. 1.9.0")
    p.add_argument("--build", required=True, help="CFBundleVersion, which Sparkle compares")
    p.add_argument("--signature", required=True, help="sign_update's output for the .zip")
    p.add_argument("--changelog", default="CHANGELOG.md")
    p.add_argument("--minimum-system", default="13.0")
    a = p.parse_args()

    attrs = dict(re.findall(r'(sparkle:edSignature|length)="([^"]+)"', a.signature))
    if set(attrs) != {"sparkle:edSignature", "length"}:
        sys.exit(f"Unexpected sign_update output: {a.signature!r}")
    notes = to_html(changelog_section(a.changelog, a.version)) or f"<p>Pawformance {a.version}</p>"
    url = f"{REPO}/releases/download/v{a.version}/Pawformance.zip"

    sys.stdout.write(f"""<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Pawformance</title>
    <link>{REPO}</link>
    <description>Pawformance updates</description>
    <language>en</language>
    <item>
      <title>Pawformance {html.escape(a.version)}</title>
      <pubDate>{formatdate(usegmt=True)}</pubDate>
      <sparkle:version>{html.escape(a.build)}</sparkle:version>
      <sparkle:shortVersionString>{html.escape(a.version)}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>{html.escape(a.minimum_system)}</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>{REPO}/releases/tag/v{html.escape(a.version)}</sparkle:fullReleaseNotesLink>
      <description><![CDATA[
{notes}
      ]]></description>
      <enclosure url="{url}" sparkle:edSignature="{attrs['sparkle:edSignature']}" length="{attrs['length']}" type="application/octet-stream"/>
    </item>
  </channel>
</rss>
""")


if __name__ == "__main__":
    main()
