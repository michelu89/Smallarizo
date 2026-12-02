# Testing Smallarizo by hand

This checklist covers what the automated tests cannot check: real mouse gestures between apps and everyday behaviour. Tick off what works and note anything odd (ideally with a screenshot).

## 0. Preparation

1. Build the third-party libraries (only once, or after a version change):
   `Scripts/build-all.sh` – it ends with `done. Vendor: OxiPNG.xcframework QPDF.xcframework WebP.xcframework`.
2. Open `Smallarizo.xcodeproj` in Xcode, scheme **Smallarizo**, destination **My Mac**.
3. Signing: no team is needed (“Sign to Run Locally”).
4. **⌘R**. The icon appears in the menu bar. There is no Dock icon.

## 1. Drop zone and menu bar

- [ ] Pick up an **image, PDF or folder** in the Finder: the drop zone slides in at the chosen position (default: right) with a springy animation.
- [ ] Pick up a **text file, ZIP or music file**: **nothing** appears.
- [ ] Hover over “Automatic”: the area is highlighted slightly, text “Release to shrink”.
- [ ] Let go *without* dropping: the drop zone slides out again.
- [ ] After dropping, the drop zone stays open and shows the result card(s): thumbnail, name, “3.4 MB → 820 kB −76 %” and a sentence about what happened.
- [ ] Below the result: **Share** (share menu: Messages, Mail, AirDrop, installed messengers), **Email** (new email with attachments), **Copy**, and the card can be dragged out.
- [ ] **X** on a card removes exactly that file; the X at the top only hides the drop zone (the list stays), **“Done”** ends the session and clears the list.
- [ ] **Collecting:** with a result already shown, dragging another file keeps the cards and shows **“Add more”** at the top (last used goal first). New files appear at the **top** of the list. This also applies to “Choose files…”, the Finder service, “Open With” and screenshots.
- [ ] Share / Email / Copy / Show in Finder apply to **all** cards; the summary at the top can be dragged out (all files at once). The 5 MB question for email counts all cards together.
- [ ] While work is still running, more files can be dropped and finished cards removed with X.
- [ ] After sharing, a new email or a successful drag-out, the drop zone slides out. If the pointer is on the drop zone, it stays open; otherwise it closes after about 2 minutes.
- [ ] Menu bar icon: window with **“Choose files…”**, the current result (Share, Copy, Remove), history, “… saved”, “Settings…”, “Quit” – **no** drop zone.
- [ ] “Choose files…” → choose files → “Choose a goal” appears at the chosen position.

## 2. Dragging in – sources

Drag one image from each source onto **Automatic**:

- [ ] Finder (single image, several images, a folder with subfolders)
- [ ] Photos app (drag a photo straight from the library → arrives as a file promise)
- [ ] Safari: drag an image from a web page
- [ ] Chrome: drag an image from a web page
- [ ] Preview: drag a thumbnail from the sidebar
- [ ] Screenshot (⇧⌘4): drag it straight from the floating thumbnail in the bottom right
- [ ] iCloud Drive file that is only in the cloud (cloud icon): the card shows “Downloading from iCloud”, then continues normally
- [ ] A damaged file (e.g. a text file renamed to `.jpg`): shows as failed, the app keeps running
- [ ] An animated image: “Animated – left unchanged”
- [ ] Clicking a tile opens the file picker (alternative to dragging)

## 3. Goals and email

With one large photo (HEIC from an iPhone), one screenshot (PNG) and one WebP each:

- [ ] **Automatic** – clearly smaller, no visible difference; sentence e.g. “Smaller, no visible difference”
- [ ] **Fit to size** – target 1 MB / 2 MB / 5 MB / custom; sentence “Now fits in 2 MB”
- [ ] **Tiny** – even smaller, quality still acceptable
- [ ] An already very small JPEG: “Already optimal”
- [ ] Several large photos on “Automatic”, then **Email**: if they are over 5 MB together, “Shrink to 5 MB for email” / “Attach as they are” appears. The first option shrinks and then opens the email.
- [ ] Under 5 MB, **Email** immediately opens a new email **in your default mail app** (other mail apps: new message with attachments; Apple Mail: with recipient, if set)
- [ ] If opening fails, a hint and the share menu appear – the drop zone stays usable
- [ ] Progress ring on the thumbnail; **Esc** / “Cancel” stops a large batch

## 4. PDF

- [ ] A PDF with large photos (e.g. a scanned report) on **Automatic**: clearly smaller, text still selectable and searchable
- [ ] While working, “Page X of Y” is shown
- [ ] Password-protected PDF: a password field appears in the card; wrong password → “Wrong password”; correct → the result still opens in Preview only with the same password
- [ ] Digitally signed PDF: “Signed PDF – left unchanged”
- [ ] PDF with form fields: the fields still work after compressing
- [ ] **⌥-click** on the PDF result: comparison with two synchronised page views

## 5. Dragging out and sharing

Drag the result field (“14.2 MB → 3.1 MB −78 %”) into each target:

- [ ] Mail: new email → the attachment is the *compressed* file
- [ ] Safari: upload field of a web page (e.g. a form with a “Choose file” drop area)
- [ ] Chrome: upload field of a web page
- [ ] Slack: drag into a message
- [ ] Finder: drag onto the desktop → the file is copied, the original stays unchanged
- [ ] After a successful drop, the floating drop zone disappears
- [ ] **⌘C** (after clicking into the drop zone) and then **⌘V** in the Finder: copies the result files
- [ ] **Space** on the result: Quick Look opens the result file

## 6. No purchase, no tip

- [ ] Nowhere in the app (drop zone, results, menu bar, settings) is there any hint of a purchase, donation or tip

## 7. All features available

- [ ] **Loupe with zoom**: click a result → comparison window → **“Loupe”** button at the top → 100 % / 200 % (also directly with ⌥-click)
- [ ] **History**: menu bar window → “History (24 hours)” is always visible (also when empty, with a hint), can be expanded, entries can be dragged out
- [ ] **Save next to the original**: Settings → Save location → for the first image the app asks once for the folder; afterwards `Name-small.jpg` (German: `Name-klein.jpg`) is next to the original
- [ ] **Shortcuts**: Shortcuts app → action “Shrink images” (Smallarizo) with goal and, if needed, target size in MB → test with photos

## 8. Settings (three tabs)

- [ ] **General:** turn “Show drop zone while dragging” off → nothing appears while dragging; turn it back on
- [ ] **General:** turn “Open at login” on → log out/in → the app runs; turn it off again
- [ ] **General:** changing the keyboard shortcut (e.g. ⌥⌘S) takes effect immediately
- [ ] **General:** enter an email recipient → the “Email” button fills it into the new email
- [ ] **Saving:** set a custom target size → it appears in the size choice of the drop zone
- [ ] **Saving:** “Delete results now”
- [ ] **About:** version, license “Smallarizo – GPL-3.0”, “Open-source licences” (Smallarizo, libwebp, oxipng, qpdf, libjpeg-turbo, Rust crates with full text)
- [ ] “You saved …” is shown in the menu bar window and survives a restart

## 9. Robustness

- [ ] 200+ photos at once: the app stays responsive, Activity Monitor shows well under 1 GB of memory
- [ ] VoiceOver (⌘F5): tiles are read as buttons with name and hint, progress as a percentage
- [ ] Sleep during a batch: everything continues normally afterwards

## 10. Finder context menu, “Open With”, shortcut as Quick Action

- [ ] **Right-click → Services:** select images/PDFs/folders in the Finder → right-click → **“Services”** at the bottom (on some Macs under **“Quick Actions”**) → **“Shrink with Smallarizo”**. “Choose a goal” appears at the chosen position.
  - If the entry is missing: **System Settings → Keyboard → Keyboard Shortcuts… → Services → Files and Folders** → turn on “Shrink with Smallarizo”. After the first launch, macOS may need a Finder restart or a log out/in before it knows the service.
  - A custom keyboard shortcut can be set there as well.
- [ ] **Open With:** right-click → “Open With” → **Smallarizo** → “Choose a goal” appears.
- [ ] Smallarizo does **not** become the default app for images or PDFs (double-click still opens Preview).
- [ ] **Shortcut as Quick Action:** Shortcuts app → new shortcut → add the action **“Shrink images” (Smallarizo)** → in the details on the right tick **“Use as Quick Action”** and **“Finder”** → allow the input “Images” and “PDF documents”. The shortcut then appears in the Finder under right-click → **Quick Actions**.

## 11. New screenshots: offer at the edge (optional, off by default)

- [ ] Settings → General → turn on “New screenshots: offer at the edge” → choose a folder (the desktop is preselected; if your screenshots go elsewhere, e.g. changed under ⇧⌘5 → Options, choose that folder).
- [ ] ⇧⌘4 → after one or two seconds the result card of the new screenshot slides in on the right and disappears after about 12 seconds (it stays while the pointer is on it).
- [ ] Three screenshots in quick succession → **one** result with three cards.
- [ ] Older screenshots in the folder are never processed; the original stays unchanged.
- [ ] Rename/delete the folder → the setting turns itself off with a hint.
- [ ] Quit and relaunch the app → watching continues, only new screenshots are offered.
- [ ] The clipboard is **never** read automatically.

## 12. Window transitions (calm, no flicker)

- [ ] Drag a file over the drop zone and move slowly from “Automatic” to “Fit to size” and “Tiny” → the highlight moves directly from tile to tile without a flash; the other tiles are dimmed slightly.
- [ ] Drop → drop zone → “Shrinking…” → result: the area grows/shrinks **together** with the content, nothing jumps.
- [ ] With a result open, drag in another file (“Add more”) and drag it away again → smooth return to the result.
- [ ] System Settings → Accessibility → Display → turn on “Reduce motion” → only cross-fades, no movement.
- [ ] Click the handle, drag a file, drop, “Add more”, “Combine into one PDF”/“Cancel”, “Done”: the glass area grows and shrinks smoothly, nothing stutters or jumps, the window does not flicker.
- [ ] With the drop zone open, click into the empty area above or below it (e.g. a Finder window behind it): the click arrives there.
- [ ] Try all 8 positions once (Settings → General), opening and closing the drop zone each time.
- [ ] Keyboard shortcut (⌃⌥⌘K): the drop zone opens at the chosen position.

## 13. Paste with ⌘V

- [ ] Screenshot straight to the clipboard: ⌃⇧⌘4 (or ⌃⇧⌘3) → click the handle → ⌘V → “Choose a goal” with 1 file → choose a goal → card “Pasted image … .png”; “Copy” is highlighted in blue → paste into an email/chat.
- [ ] Copy images/PDFs in the Finder (⌘C) → open the drop zone → ⌘V → same as dropping.
- [ ] Only text copied → ⌘V → hint “The clipboard contains no image and no file.”
- [ ] macOS should not ask “… would like to paste from the clipboard” on ⌘V.
- [ ] Without ⌘V, Smallarizo never reads the clipboard (no hint, no prompt when opening).

## 14. Honest quality

- [ ] Drop zone: below the goals a short line says what happens – “Looks like the original”, “As good as possible up to 2 MB”, “Much smaller, visibly softer”.
- [ ] Every result card shows a coloured dot with “Lossless”, “No visible difference” (green), “Slightly visible” (yellow) or “Clearly visible” (orange).
- [ ] Large photo with “Fit to size” 5 MB: the result is as small as with “Automatic” (not just under 5 MB), green label, no extra button.
- [ ] Large photo with a small custom size (e.g. 0.2 MB): yellow/orange label, below it “Use better quality (… MB)” and, if applicable, “Then over 0.2 MB”. Click → the card shows the better version; “Use smaller version” undoes it. The total at the top adjusts.
- [ ] “Tiny”: after a short time “Use better quality (…)” appears (computed in the background).
- [ ] Email over 5 MB → below “Shrink to 5 MB for email” it says “As good as possible up to 5 MB”.

## 15. Before/after comparison

- [ ] Click a result card or “Compare” → window with original and result, fitted, with a slider. No zoom.
- [ ] PDF card → the comparison shows the first page.
- [ ] ⌥-click → loupe with zoom.

## 16. Formats and format changes

- [ ] Drag only a PSD, ZIP or text file → the drop zone stays closed, the handle briefly turns grey.
- [ ] Drag an empty folder → the drop zone stays closed; a folder with photos → it opens (without stalling).
- [ ] Drop a TIFF or BMP photo → JPEG, the card shows “TIFF → JPEG” (hover: explanation); while dragging, a line below “Automatic” says that TIFF is saved as PNG or JPEG.
- [ ] Logo with transparency as TIFF → PNG, transparency is kept.
- [ ] Still GIF → PNG (“Still image, much smaller as PNG”); animated GIF → unchanged.
- [ ] Multi-page TIFF → “Multi-page TIFF – left unchanged”.
- [ ] Drop an AVIF → it is read (JPEG or “Already optimal”).
- [ ] “Keep original format” on a TIFF card → TIFF again; “Back to JPEG” undoes it.
- [ ] SVG from a graphics app → “SVG cleaned up – stays perfectly sharp”, clearly smaller, looks the same. With “Choose files…” and only SVGs → only “Automatic” can be chosen.
- [ ] Drop a PSD together with a JPEG → “skipped: … .psd”.
- [ ] Settings → Saving → Output format: try “Keep file format” and “Save as WebP for websites”; the email path stays JPEG.

## 17. Combine into one PDF

- [ ] Shrink at least **two** files (PDFs and images mixed: JPEG, PNG, HEIC, WebP, PDF) → **“Combine into one PDF”** appears below the cards (not with a single card).
- [ ] Click → list in card order; change the order by **dragging** or with the **▲▼ arrows**.
- [ ] Size: **“Automatic”** or **“Fit to size”** (same sizes as elsewhere, 1/2/5 MB or custom size).
- [ ] **“Create PDF”** → new card “Combined.pdf” at the top with “x pages from y files” and its size; the single cards stay until “Done”.
- [ ] Open the PDF in Preview: the page order is right; text of the original PDFs is selectable/searchable; photos are the right way up (including portrait iPhone photos), without margins, at A4 width.
- [ ] The **originals** are always combined, not the compressed versions – the result is compressed once afterwards.
- [ ] Password-protected PDF: enter the password in the card first → it is reused for combining (only in memory, until “Done”) → hint “Note: the new PDF has no password.”
- [ ] Signed PDF: a warning beforehand that the digital signature is no longer valid in the new PDF, and a hint in the card afterwards.
- [ ] Animated image (GIF/APNG): only the first frame goes into the PDF, with a hint.
- [ ] Unreachable target (e.g. 1 MB with many large photos) → “1 MB not reachable – as small as possible” with the actual size.
- [ ] Known limits: bookmarks of the original PDFs are missing (hint); form fields stay visible but may no longer be fillable; no page editing (rotate/delete) – use Preview for that.

## 18. Edge handle and position

- [ ] After launch, a slim, subtle handle is visible at the chosen position (default: right, centred). It takes no focus: the front app stays active, clicks next to it work normally.
- [ ] Hover over the handle → it gets a little stronger and a tooltip appears. Click → the drop zone opens (empty with a “Choose files…” button, or with the open results). It stays open when the pointer leaves. Clicking the handle again, the X or Esc closes it.
- [ ] Drag an image across the screen → the drop zone opens fully at the handle’s position; the handle stays visible.
- [ ] Settings → General → “Where it appears” (grid): click each of the 8 positions → the handle jumps there immediately; the next drag opens the drop zone from there (corners from the side, top/bottom from the top/bottom).
- [ ] The menu bar window has no position choice. Turn “Show handle at the edge” off → no handle, dragging works as before.
- [ ] Dock left/right/bottom (System Settings → Desktop & Dock) → handle and drop zone never sit under the Dock or the menu bar.
- [ ] Connect/disconnect a second display or change the resolution → the handle sits correctly again afterwards.
- [ ] Two displays, setting “Screen: With the mouse”: drag a file on the second display → the drop zone opens there at the chosen position, the handle moves along and stays there.
- [ ] “Screen: Main screen” → handle and drop zone are always on the display with the menu bar.
- [ ] An app in full screen → no handle there; on normal desktops (all Spaces) it is visible.
- [ ] Relaunch the app → position and handle setting are kept.
- [ ] Drag/drop files quickly several times and switch the position → no crash, no jumping.
- [ ] Settings → Saving → “Location”: the folder is shown (with ~), “Show in Finder” opens it.
- [ ] Settings → About → Open-source licences: every entry shows name, version, license type and copyright holder at the top, then the license texts with consistent headings.

## 19. Language

1. Settings → General → “Language” → “Deutsch”. Below it, “Takes effect after Smallarizo restarts.” appears.
2. Press “Restart now” (if results are open, the app asks first). Smallarizo restarts in German: menu, window, settings, sizes with a comma (“1,2 MB”), new files end in “-klein”.
3. The same with “English”: English texts, “1.2 MB”, suffix “-small”.
4. Choose “Same as system” and restart: Smallarizo follows the order in System Settings → General → Language & Region again.
5. Alternatively, “Change in System Settings …” opens the per-app language setting there.

## 20. Originals stay untouched

1. Settings → Saving: there are only “Keep ready to drag out only”, “Save next to the original” and “Save to folder”.
2. “Save next to the original” twice with the same file: the second file is called “… -small 2”, nothing is overwritten, the original is unchanged (same size and modification date in the Finder).
3. “Save to folder” with a file whose name already exists in the target folder: the new file is called “… 2”.
4. Anyone who previously had “Replace original” set finds “Save next to the original” after the update.

## 21. If something goes wrong: log

Smallarizo writes a local log (no file contents, nothing leaves the Mac). Run this in Terminal right after the problem and attach the output:

`/usr/bin/log show --predicate 'subsystem == "app.smallarizo.mac"' --last 15m --info`
