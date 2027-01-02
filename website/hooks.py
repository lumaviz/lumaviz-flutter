"""Builds parts of the docs from the repository itself, so they can't drift.

A page writes one of these on a line of its own:

[[sample charts/line]]           the sample's picture, a button that runs it
                                 in the page, and links to its full source
[[sample charts/line:chart]]     the same, then the part of its source
                                 between "--8<-- [start:chart]" and [end:chart]
[[code charts/candlestick:renderer]]   only that part of the source
[[options LvLineSeries]]         a table of a class's constructor options,
                                 with types, defaults and doc comments
[[cards charts/line grid/basic]] a card for each sample, linking to its page
[[catalogue]]                    every sample as a card, under its group

Samples come from apps/gallery/lib/src/catalog.dart, their pictures from
apps/gallery/tool/make_samples.sh. An unknown name fails the build.
"""

import html
import re
from pathlib import Path

from mkdocs.exceptions import PluginError

REPO = Path(__file__).resolve().parent.parent
GALLERY = REPO / "apps/gallery"
SOURCE = "https://github.com/lumaviz/lumaviz-flutter/blob/main/apps/gallery/"
API = "https://pub.dev/documentation/{0}/latest/{0}/{1}-class.html"

samples = {}
groups = []
classes = {}


def _fail(message):
    raise PluginError(f"hooks.py: {message}")


# --- Samples ----------------------------------------------------------------


def _string(text):
    """A Dart single-quoted string's value."""
    return text.replace("\\$", "$").replace("\\'", "'")


def _read_catalogue():
    samples.clear()
    groups.clear()
    text = (GALLERY / "lib/src/catalog.dart").read_text()
    s = r"'((?:[^'\\]|\\.)*)'"
    found = re.compile(
        rf"(?P<group>SampleGroup\(\s*{s},\s*{s},\s*<Sample>)"
        rf"|(?P<sample>\bSample\(\s*{s},\s*{s},\s*{s},)"
    )
    groups.append(("Whole screens", "Every component at work together.", []))
    marks = list(found.finditer(text))
    for i, m in enumerate(marks):
        if m["group"]:
            groups.append((_string(m[2]), _string(m[3]), []))
            continue
        end = marks[i + 1].start() if i + 1 < len(marks) else len(text)
        rest = text[m.end() : end]
        docs = re.search(r"docs: '([^']*)'", rest)
        height = re.search(r"height: (\d+)", rest)
        source = re.search(r"source: '([^']*)'", rest)
        sample = {
            "id": m[5],
            "title": _string(m[6]),
            "summary": _string(m[7]),
            "docs": docs[1],
            "height": int(height[1]) if height else 440,
            "source": source[1] if source else f"lib/samples/{m[5]}.dart",
        }
        samples[m[5]] = sample
        groups[-1][2].append(sample)
    if len(samples) < 40:
        _fail("could not read the samples in catalog.dart")


def _sample(name):
    if name not in samples:
        _fail(f"no sample named {name}")
    return samples[name]


def _pictures(sample, root, lazy=True):
    name = sample["id"].replace("/", "-")
    folder = Path(__file__).parent / "docs/assets/samples"
    for suffix in ("", "-dark"):
        if not (folder / f"{name}{suffix}.webp").exists():
            _fail(f"no picture of {sample['id']}: run tool/make_samples.sh")
    alt = html.escape(f"{sample['title']}: {sample['summary']}", quote=True)
    load = ' loading="lazy"' if lazy else ""
    return "".join(
        f'<img src="{root}assets/samples/{name}{suffix}.webp#only-{theme}"'
        f' alt="{alt}"{load}>'
        for suffix, theme in (("", "light"), ("-dark", "dark"))
    )


def _figure(name, root):
    s = _sample(name)
    return (
        f'<figure class="lv-sample" data-sample="{root}demo/#/embed/{s["id"]}"'
        f' data-height="{s["height"]}" data-title="{html.escape(s["title"])}">'
        f'<div class="lv-stage">{_pictures(s, root, lazy=False)}</div>'
        '<figcaption>'
        '<button type="button" class="lv-run">Run it here</button>'
        f'<a href="{root}demo/#/{s["id"]}">Open in the demo</a>'
        f'<a href="{SOURCE}{s["source"]}">Full source</a>'
        "</figcaption></figure>\n"
    )


def _code(target):
    name, _, section = target.partition(":")
    path = GALLERY / _sample(name)["source"]
    lines = path.read_text().split("\n")
    marks = [i for i, line in enumerate(lines) if f":{section}]" in line]
    if len(marks) != 2:
        _fail(f"{path.name} has no section {section}")
    part = [
        line for line in lines[marks[0] + 1 : marks[1]] if "--8<--" not in line
    ]
    indent = min(
        (len(line) - len(line.lstrip()) for line in part if line.strip()),
        default=0,
    )
    text = "\n".join(line[indent:] for line in part)
    if text.startswith("child: "):
        text = text.removeprefix("child: ").rstrip().removesuffix(",")
    return f"```dart\n{text}\n```\n"


def _card(s, root):
    return (
        f'<a class="lv-card" href="{root}{s["docs"]}">'
        f'{_pictures(s, root)}<strong>{html.escape(s["title"])}</strong>'
        f'<span>{html.escape(s["summary"])}</span></a>'
    )


def _cards(items, root):
    return (
        '<div class="lv-cards">'
        + "".join(_card(s, root) for s in items)
        + "</div>\n"
    )


def _catalogue(root):
    parts = []
    for title, summary, items in groups:
        parts.append(f"## {title}\n\n{summary}\n\n")
        if title == "Whole screens":
            # They have no page of their own: run them right here.
            for s in items:
                parts.append(
                    f"### {s['title']}\n\n{s['summary']}\n\n"
                    + _figure(s["id"], root)
                    + "\n"
                )
        else:
            parts.append(_cards(items, root) + "\n")
    return "".join(parts)


# --- Options ----------------------------------------------------------------


def _closing(text, start):
    """The index of the bracket that closes the one at [start]."""
    pairs = {"(": ")", "{": "}", "[": "]"}
    depth = 0
    quote = None
    for i in range(start, len(text)):
        c = text[i]
        if quote:
            if c == quote and text[i - 1] != "\\":
                quote = None
        elif c in "'\"":
            quote = c
        elif c in pairs:
            depth += 1
        elif c in pairs.values():
            depth -= 1
            if depth == 0:
                return i
    _fail("unbalanced brackets")


def _split(text):
    """Splits at the commas outside brackets, angle brackets included."""
    parts, depth, last = [], 0, 0
    for i, c in enumerate(text):
        if c in "([{<":
            depth += 1
        elif c in ")]}" or (c == ">" and text[i - 1] != "="):
            depth -= 1
        elif c == "," and depth == 0:
            parts.append(text[last:i])
            last = i + 1
    parts.append(text[last:])
    return [p.strip() for p in parts if p.strip()]


def _read_classes():
    classes.clear()
    head = re.compile(
        r"^(?:abstract |final |sealed |base |interface )*class (Lv\w+)"
        r"(?:<[^{]*?>)?(?: extends (\w+))?[^{]*\{",
        re.M,
    )
    field = re.compile(
        r"((?:^  ///.*\n)*)(?:^  @\w+\n)*^  (?:late )?final ([^;=]+?) (\w+);",
        re.M,
    )
    for path in sorted((REPO / "packages").glob("*/lib/src/**/*.dart")):
        text = path.read_text()
        for m in head.finditer(text):
            body = text[m.end() - 1 : _closing_brace(text, m.end() - 1)]
            classes[m[1]] = {
                "package": path.relative_to(REPO / "packages").parts[0],
                "super": m[2],
                "body": body,
                "fields": {
                    f[3]: (" ".join(f[2].split()), f[1])
                    for f in field.finditer(body)
                },
            }


def _closing_brace(text, start):
    """A class ends at the first line that is only a closing brace."""
    end = re.compile(r"^\}", re.M).search(text, start)
    return end.end() if end else len(text)


def _constructor(name):
    body = classes[name]["body"]
    m = re.search(rf"^  (?:const )?{name}\(", body, re.M)
    if not m:
        _fail(f"{name} has no unnamed constructor")
    start = m.end() - 1
    inner = body[start + 1 : _closing(body, start)]
    return [
        p
        for part in _split(inner)
        for p in (_split(part[1:-1]) if part[0] in "{[" else [f"required {part}"])
    ]


def _field(name, option):
    while name in classes:
        if option in classes[name]["fields"]:
            return classes[name]["fields"][option]
        name = classes[name]["super"]
    return None


def _super_default(name, option):
    """The default a super parameter takes from the superclass."""
    parent = classes[name]["super"]
    if parent not in classes:
        return None
    for p in _constructor(parent):
        m = re.search(rf"(this|super)\.{option}(?:\s*=\s*(.*))?$", p, re.S)
        if m:
            return m[2] or (
                _super_default(parent, option) if m[1] == "super" else None
            )
    return None


def _doc(comment):
    lines = [line.strip()[3:].strip() for line in comment.split("\n") if line]
    first = []
    for line in lines:
        if not line or line.startswith("```"):
            break
        first.append(line)
    text = " ".join(first)
    text = re.sub(r"\[([\w.]+)\](?!\()", r"`\1`", text)
    return text.replace("|", "\\|").replace("<", "&lt;")


def _options(name):
    if name not in classes:
        _fail(f"no class named {name}")
    rows = []
    for p in _constructor(name):
        required = p.startswith("required ")
        m = re.search(r"(this|super)\.(\w+)(?:\s*=\s*(.*))?$", p, re.S)
        if not m or m[2] == "key":
            continue
        found = _field(name, m[2])
        if not found or not found[1]:
            _fail(f"{name}.{m[2]} has no doc comment")
        default = m[3]
        if default is None and m[1] == "super" and not required:
            default = _super_default(name, m[2])
        if required:
            shown = "required"
        elif default is None:
            shown = "none" if found[0].endswith("?") else ""
        else:
            shown = "`" + re.sub(r"^const ", "", " ".join(default.split())) + "`"
        kind = found[0].rstrip("?") if not found[0].endswith(")?") else found[0]
        rows.append(f"| `{m[2]}` | `{kind}` | {shown} | {_doc(found[1])} |")
    url = API.format(classes[name]["package"], name)
    return (
        "| Option | Type | Default | |\n| --- | --- | --- | --- |\n"
        + "\n".join(rows)
        + "\n{ .lv-options }\n\n"
        + f"[`{name}` in the API reference]({url})\n"
    )


# --- MkDocs -----------------------------------------------------------------


def on_pre_build(config, **_):
    _read_catalogue()
    _read_classes()
    docs = Path(config["docs_dir"])
    for s in samples.values():
        page = s["docs"].rstrip("/")
        if not any(
            (docs / p).exists() for p in (f"{page}.md", f"{page}/index.md")
        ):
            _fail(f"{s['id']} links to {s['docs']}, which has no page")


def on_page_markdown(markdown, page, **_):
    root = "../" * page.url.count("/")

    def build(m):
        kind, rest = m[1], (m[2] or "").split()
        if kind == "sample":
            name, _, section = rest[0].partition(":")
            return _figure(name, root) + ("\n" + _code(rest[0]) if section else "")
        if kind == "code":
            return _code(rest[0])
        if kind == "options":
            return _options(rest[0])
        if kind == "cards":
            return _cards([_sample(n) for n in rest], root)
        return _catalogue(root)

    return re.sub(
        r"^\[\[(sample|code|options|cards|catalogue)(?: ([^\]]+))?\]\]$",
        build,
        markdown,
        flags=re.M,
    )


def on_serve(server, **_):
    server.watch(str(GALLERY / "lib"))
    server.watch(str(REPO / "packages"))
    return server
