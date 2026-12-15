# Transcription

How to turn one page into Markdown.

## Sources per page

| Type | Read |
| --- | --- |
| `digital` | `page-NNNN.txt`. Copy the text exactly; never retype it from memory |
| `scanned` | `page-NNNN.png` |
| `mixed` | `page-NNNN.txt` for the text, `page-NNNN.png` for structure, charts, diagrams and images, and for text that exists only in the image |

If the text of a digital page does not show its structure (for example a table without borders), render it: `scripts/extract.py <work> --page N`.

## Text

- Keep the reading order. In multi-column pages, finish one column before the next.
- Use headings, lists, bold and footnotes where the page shows them.
- A header or footer repeated on every page is written once, at the top of the document. Page numbers are replaced by the page markers.
- Join words hyphenated only because of a line break.
- Rotated pages are read in their correct orientation.

## Tables

- Write them as Markdown tables with every row and column.
- Repeat a merged cell's value only if the merge clearly covers those cells; otherwise leave them empty.
- A table that continues on the next page stays in one table per page, with a note `(continues)`.
- An unreadable cell is `[NOT DETECTED: cell]`.

## Charts

Write a table with the title, the series and the values printed on the chart. A value that is not printed is `[NOT DETECTED: value not printed]`, even if the axis suggests it.

## Diagrams

Diagrams that connect shapes (flowcharts, organization charts, Visio drawings) become a `mermaid` block:

- Use the labels exactly as written.
- Include only connections that are visibly drawn, with their direction.
- A connection whose ends or direction are unclear is not drawn; list it below the block as `[NOT DETECTED: connection between <a> and <b>]`.

## Images, stamps, signatures and handwriting

- Image: `> **Image:** <short description of what is visible>`. Do not identify people.
- Stamp or signature: `> **Stamp:** <legible text>` or `> **Signature:** present`. Attribute a name only if it is printed with it.
- Handwriting: transcribe it only if it is clearly legible, and prefix it with `(handwritten)`.

## Reading page images

- If text is small or faint, zoom in before marking it: `scripts/extract.py <work> --page N --region 0,50,100,75` (x0,y0,x1,y1 in percent of the page).
- Names, amounts, dates, identifiers and legal references are read character by character. One doubtful character makes the whole value `[NOT DETECTED: <what>]`.
- Context never settles a doubt: a likely word is still a guess.
