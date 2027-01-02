# Films

`movie holiday.mp4` plays a film in the window, and the browser plays the ones on web pages. All of it is written in Blood: there's no FFmpeg and nothing else from outside.

## In a window: `movie`

| To | Do this |
|---|---|
| Pause, or go on | Press Space, or click the picture |
| Go 10 seconds back or forward | Press the left or right arrow |
| Go to any place | Move the mouse, and click the line at the bottom |
| Fill the screen | Click the circle next to the red one, or pick View, Fill Screen |
| Stop | Press Escape |

## On web pages

Films and sound on a page play if the page has them as plain MP4 files. If the page asks for controls, the browser draws its own: play, where you
are, how much is here already, and sound on or off. Click the picture to pause. Many pages draw controls themselves, and those work too.

Nothing with sound starts by itself. It has to wait until you've clicked something on the page. Silent films may start, but only while you can see them.

The browser fetches a film in pieces of 512 KB, and only a few ahead of where you are. It starts once the film is nearly in view. If a server can't
send pieces, the whole film has to come at once, and then it can be at most 48 MB.

**YouTube works**, on its own site and inside other pages. Its scripts put a film together from many small parts, and change to a sharper or smaller
one while it plays (Media Source Extensions). Other sites that do it this way may work too, if they have H.264 pictures and AAC sound. Parts of one film can take
up to 96 MB, and what you've seen already goes first.

**Vimeo works** too. Protected films don't, there or on Netflix: they're encrypted, and only browsers that the film companies trust get the
keys. WAV and MP3 on pages don't play either. Pages that ask are told so.

## What it can play

MP4 files with H.264 pictures and AAC sound. That's what phones, cameras and most websites make.

It can't play these yet, and says so: H.265, VP9 and AV1, interlaced films, more than 8 bits for each colour, and protected films. It doesn't
know subtitles. Of sound stored as HE-AAC you hear only the lower half, which is duller. `movie` can't play MP4 files made for streaming, in many small parts.
The browser can, but only if a script hands them over.

`movie` may jump to a place a little before or after the one you picked. Pictures are built from the ones before them, so it has to start at one that
stands alone.

## How it works

| File | What it does |
|---|---|
| `programs/movie.blood` | The program: reads the file, keeps pictures and sound together, and listens to you |
| `programs/film_view.blood` | Turns a picture into pixels, as large as it fits. Several cores share the work |
| `programs/video/mp4.blood` | Finds the pictures and the sound in the file |
| `programs/video/mp4_parts.blood` | The same for films that come in many small parts |
| `programs/video/aac.blood` | Decodes sound |
| `programs/video/h264.blood` | Decodes pictures: which ones to keep, and in which order |
| `programs/video/h264_headers.blood` | The descriptions in front |
| `programs/video/h264_blocks.blood` | The blocks of a picture |
| `programs/video/h264_motion.blood`, `h264_moves.blood` | Blocks that come from other pictures, and how they moved |
| `programs/video/h264_guess.blood` | Blocks that are guessed from what's around them |
| `programs/video/h264_transform.blood` | Turns numbers into pixels |
| `programs/video/h264_filter.blood` | Smooths the edges between blocks |
| `programs/video/h264_codes.blood`, `bits.blood` | Reads numbers from the file |
| `programs/video/vectors.blood` | Small steps on 16 pixels at a time, for the files above |
| `programs/video/h264_tables.blood`, `aac_tables.blood` | Tables from the standards |

The sound is the clock. A gap in sound is easier to notice than a late picture, so a picture that's late is left out.

The decoders only compute. They can't open files or reach the network, and `movie` only has the rights `window`, `sound` and `names:read`. A
film comes from anywhere, so every number in it is checked. What's damaged looks or sounds wrong for a moment, and then it goes on.

### What makes it fast

These are the things that mattered. A 1080p picture took 24.7 ms in Parallels, and now takes 10.7. The slowest one went from 33 ms to 23. Films
with 30 pictures a second leave 33 ms for each, and those with 60 leave 17.

- **16 pixels at a time.** Moving blocks, mixing them and smoothing edges use the processor's vector instructions, which every 64-bit ARM has.
  First our compiler had to learn to keep vectors in registers.
- **No guessing.** Most of a film is one long row of yes-or-no answers, and nobody can predict them, the processor neither. It lost more time on
  wrong guesses than on the work. So `learned` works out both answers and picks one, without a branch.
- **Ready answers.** What to do after each yes or no comes from one table, rather than from several steps.

`trace movie holiday.mp4` shows where the time goes now. It's spread over about 20 functions, none above 10%. The next big step would be to
share a picture's work between cores.

### In the browser

The page and the decoders are on different threads, so a page doesn't have to wait for its film. They send each other messages:

| File | What it does |
|---|---|
| `tools/browser/window/page_films.blood` | The page's side: what scripts can ask, fetching the pieces, and showing the pictures |
| `tools/browser/window/films.blood` | The other side: keeps the pieces, decodes, plays the sound, and sends pictures when it's time for them |
| `tools/browser/window/film_controls.blood` | The controls |
| `tools/browser/window/media_source.blood` | What scripts use to hand over a film in parts. Only remembers what they can ask for |
| `tools/browser/window/fed_films.blood` | Takes in the parts, keeps them in order, and finds what comes next |
| `programs/film_parts.blood` | Times and sound, for both programs |

The page fetches the pieces itself, by the same rules as everything else on it.

Scripts can hand over any moment of a film in any order, take parts away, and go on in another size. So what comes next is looked up again every time.
Another size needs a new decoder, which starts once every picture from the old one was shown. Gaps of up to a tenth of a second are played over.

`media_source.idl` describes what scripts see. The engine's generator makes `gen_media_source.blood` and its tables from it, and they're in `engine.patch`.
While a script runs, the engine hands it the page's state field by field: see `host_lend.blood`. A new field of `Host` has to be on that list, or what
scripts change in it is lost.

Pictures arrive up to three ahead, each with the moment it's due, and the page shows it then. At first the next one was only sent once the last was on
the screen. That news had to wait until the decoder was done with another picture, so 44% of them came too late in a 1080p film, with most of the
processor idle. Now none do.

## How it was checked

The pictures have to match FFmpeg's exactly, pixel by pixel. They did for 20 films with different features, 1,280 pictures in all. Sound matches as
well as rounding allows. 900 films that were damaged on purpose didn't crash it, and 180 more with the faster decoder. Ironworks' own compiler
and the one on the Mac make different code from it, so 64 films, 40 of them damaged, were decoded with both, on 1, 4 and 8 cores. Every pixel was the same.

These counts are from before the decoder got faster. In Parallels with 8 cores, about 1 in 80 pictures of a 1080p film with 30 a second was left out, and 1 in 50 with 60 a second. With only one core
it was 1 in 6, and more than a third. Smaller films don't need more than one core.

The browser was tried in Parallels with 720p on 1 core, 1080p on 4, and 1080p with 60 pictures a second on 8. It left none out. The controls, pages that
control a film with scripts, and films that are broken, missing, slow, or stop arriving were tried in QEMU, and so was the plain screen without a
graphics card.

Films in parts were compared with what Chromium says for the same pages: what's there, gaps, parts out of order or taken away, other sizes in the middle, and running
dry. The reader gives the same frames whether a film comes whole or 13 bytes at a time, and 9,000 damaged films didn't crash it. YouTube's player was
measured in Parallels: with 4 and 8 cores 3 pictures were left out, all at the start, and with one core 32 while the page loaded.

Vimeo was tried in Parallels with three films, on 1, 4 and 8 cores.

## Why not the graphics chip?

Most computers have a part that only decodes films. Parallels doesn't offer it. We asked the machine itself on 2027-01-01, with Parallels 27.1: among its
devices is none for films, and the graphics card's list of what it can do ends before the part about films (`virgl_caps_v2` in virglrenderer's `virgl_hw.h`:
Parallels sends 768 bytes, and that part starts at 856). It can't run our own programs on the card either. So the processor does it all. If a later version
offers it, or Ironworks runs on a real computer, this is the place to use it, with our decoder for when there's none.

An address that is a film itself, such as `example.com/holiday.mp4`, doesn't open yet. It has to be on a page.
