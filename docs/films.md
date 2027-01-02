# Films

`movie holiday.mp4` plays a film in the window. All of it is written in Blood: there's no FFmpeg and nothing else from outside.

| To | Do this |
|---|---|
| Pause, or go on | Press Space, or click the picture |
| Go 10 seconds back or forward | Press the left or right arrow |
| Go to any place | Move the mouse, and click the line at the bottom |
| Fill the screen | Click the circle next to the red one, or pick View, Fill Screen |
| Stop | Press Escape |

## What it can play

MP4 files with H.264 pictures and AAC sound. That's what phones, cameras and most websites make.

It can't play these yet, and says so: H.265, VP9 and AV1, interlaced films, more than 8 bits for each colour, and protected films. It doesn't
know subtitles. Of sound stored as HE-AAC you hear only the lower half, which is duller. MP4 files made for streaming, in many small parts, don't
work either.

It may jump to a place a little before or after the one you picked. Pictures are built from the ones before them, so it has to start at one that
stands alone.

## How it works

| File | What it does |
|---|---|
| `programs/movie.blood` | The program: reads the file, keeps pictures and sound together, and listens to you |
| `programs/film_view.blood` | Turns a picture into pixels, as large as it fits. Several cores share the work |
| `programs/video/mp4.blood` | Finds the pictures and the sound in the file |
| `programs/video/aac.blood` | Decodes sound |
| `programs/video/h264.blood` | Decodes pictures: which ones to keep, and in which order |
| `programs/video/h264_headers.blood` | The descriptions in front |
| `programs/video/h264_blocks.blood` | The blocks of a picture |
| `programs/video/h264_motion.blood`, `h264_moves.blood` | Blocks that come from other pictures, and how they moved |
| `programs/video/h264_guess.blood` | Blocks that are guessed from what's around them |
| `programs/video/h264_transform.blood` | Turns numbers into pixels |
| `programs/video/h264_filter.blood` | Smooths the edges between blocks |
| `programs/video/h264_codes.blood`, `bits.blood` | Reads numbers from the file |
| `programs/video/h264_tables.blood`, `aac_tables.blood` | Tables from the standards |

The sound is the clock. A gap in sound is easier to notice than a late picture, so a picture that's late is left out.

The decoders only compute. They can't open files or reach the network, and `movie` only has the rights `window`, `sound` and `names:read`. A
film comes from anywhere, so every number in it is checked. What's damaged looks or sounds wrong for a moment, and then it goes on.

## How it was checked

The pictures have to match FFmpeg's exactly, pixel by pixel. They did for 20 films with different features, 1,280 pictures in all. Sound matches as
well as rounding allows. 900 films that were damaged on purpose didn't crash it.

In Parallels with 8 cores, about 1 in 80 pictures of a 1080p film with 30 a second was left out, and 1 in 50 with 60 a second. With only one core
it was 1 in 6, and more than a third. Smaller films don't need more than one core.
