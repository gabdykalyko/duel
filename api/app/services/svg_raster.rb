# SVG markup this app wrote itself, to a PNG — the share cards.
#
# Active Storage blocks libvips' untrusted loaders process-wide, SVG among
# them, because uploads go through it. This unblocks only the in-memory SVG
# loader, which nothing but the cards feed; the file and stream loaders that
# an upload would reach stay blocked. vips is required here rather than at boot,
# so a machine without libvips still starts and eager-loads the app.
module SvgRaster
  module_function

  def png(svg)
    require "vips"
    Vips.block("VipsForeignLoadSvgBuffer", false)
    Vips::Image.svgload_buffer(svg).write_to_buffer(".png")
  end
end
