# frozen_string_literal: true

require_relative "test_helper"

class RasterJobTest < Minitest::Test
  def test_single_page_job_matches_pt_p900w_protocol
    tape = PrintLabelWeb::Tapes.find(12)
    pixels = ("\xff".b * (2 * tape.printable_pixels))
    # Set top-left pixel (x=0, y=0) black -> pin = 213 -> byte 26, bit (7 - 5) = bit 2 = 0x04
    pixels.setbyte(0, 0)
    bitmap = PrintLabelWeb::Bitmap.new(width: 2, height: tape.printable_pixels, pixels: pixels)

    job = PrintLabelWeb::RasterJob.build([bitmap], tape: tape, margin_dots: 14)

    # 200 zero bytes + ESC @
    assert_equal ("\x00".b * 200) + "\x1b\x40".b, job.byteslice(0, 202)
    # Page header starts at 202: ESC i a 1
    assert_equal "\x1b\x69\x61\x01".b, job.byteslice(202, 4)
    # Print info: ESC i z 0xc4 0x00 media(0x0c) 0x00 raster_count(2 LE) page_role(2) 0x00
    assert_equal "\x1b\x69\x7a\xc4\x00\x0c\x00\x02\x00\x00\x00\x02\x00".b, job.byteslice(206, 13)
    # Ends with 0x1a (print & feed)
    assert_equal 0x1a, job.getbyte(-1)

    # First raster line starts after header (202 + 4 + 13 + 4 + 4 + 4 + 5 + 2 = 238)
    assert_equal "\x47\x46\x00".b, job.byteslice(238, 3)
    first_line = job.byteslice(241, 70)
    assert_equal 0x04, first_line.getbyte(26)
  end

  def test_multi_page_job_uses_form_feed_between_pages
    tape = PrintLabelWeb::Tapes.find(12)
    blank = PrintLabelWeb::Bitmap.new(
      width: 1,
      height: tape.printable_pixels,
      pixels: "\xff".b * tape.printable_pixels
    )

    job = PrintLabelWeb::RasterJob.build([blank, blank, blank], tape: tape)

    # Page 1 ends with 0x0c, page 2 ends with 0x0c, page 3 ends with 0x1a
    assert_equal 0x1a, job.getbyte(-1)
    assert_equal 2, job.bytes.count(0x0c) - 3 # 3 media bytes are 0x0c + 2 form feeds
  end

  def test_rejects_mismatched_bitmap_height
    tape = PrintLabelWeb::Tapes.find(12)
    bad = PrintLabelWeb::Bitmap.new(width: 4, height: 10, pixels: "\xff".b * 40)

    assert_raises(ArgumentError) do
      PrintLabelWeb::RasterJob.build([bad], tape: tape)
    end
  end
end
