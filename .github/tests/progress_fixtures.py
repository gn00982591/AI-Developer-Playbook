"""Build deterministic, synthetic OOXML fixtures only in the CI scratch directory."""
import sys
import zipfile
from pathlib import Path

root = Path(sys.argv[1])
sheet = "xl/worksheets/sheet1.xml"
with zipfile.ZipFile("templates/project-progress.xlsx") as workbook:
    parts = {name: workbook.read(name) for name in workbook.namelist()}


def write(name, edits):
    with zipfile.ZipFile(root / (name + ".xlsx"), "x", zipfile.ZIP_DEFLATED) as target:
        for key, data in (parts | edits).items():
            target.writestr(key, data)


def dense(rows):
    # Keep real header, formats and validation. Include an invalid last value to
    # prove the reader visited all rows instead of trusting the dimension.
    header = parts[sheet].split(b'<x:row r="3"')[0]
    tail = b"</x:sheetData>" + parts[sheet].split(b"</x:sheetData>")[1]
    xml = bytearray(header)
    for n in range(3, rows + 3):
        value = "Invalid" if n == rows + 2 else "Done"
        xml.extend((f'<x:row r="{n}"><x:c r="B{n}"><x:v>{n}</x:v></x:c>'
                    f'<x:c r="D{n}" t="str"><x:v>Item {n}</x:v></x:c>'
                    f'<x:c r="J{n}" t="str"><x:v>{value}</x:v></x:c></x:row>').encode())
    xml.extend(tail)
    assert len(xml) < 32 * 1024**2
    write(str(rows), {sheet: bytes(xml)})


for count in (10000, 50000, 100000):
    dense(count)

mib = 1024**2
for delta in (0, 1):
    size = 32 * mib + delta
    write("xml" + str(delta), {sheet: parts[sheet].ljust(size)})
    size = 64 * mib - sum(map(len, parts.values())) + delta
    write("expanded" + str(delta), {"padding.bin": bytes(size)})
    write("entries" + str(delta), {f"padding/{i}": b"" for i in range(1024 - len(parts) + delta)})
# Oversized physical file must fail before attempting to parse a package.
with (root / "oversize.xlsx").open("xb") as output:
    output.truncate(64 * mib + 1)
