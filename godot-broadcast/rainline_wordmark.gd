extends RefCounted
## Authored lettering as vector outlines, rasterized once at room startup.

const ART := """
<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="200" viewBox="0 0 600 100">
  <title>Rainline custom geometric wordmark</title>
  <defs>
    <linearGradient id="tube" x1="0%" y1="0%" x2="0%" y2="100%">
      <stop stop-color="#eefff7"/>
      <stop offset="1" stop-color="#85e4d2"/>
    </linearGradient>
    <linearGradient id="gold" gradientUnits="userSpaceOnUse" x1="0" y1="32" x2="0" y2="70">
      <stop stop-color="#fff0b8"/>
      <stop offset=".30" stop-color="#ffffd2"/>
      <stop offset=".52" stop-color="#b67e32"/>
      <stop offset=".78" stop-color="#e6b958"/>
      <stop offset="1" stop-color="#a76a25"/>
    </linearGradient>
  </defs>
  <g fill="none" stroke="#288d84" stroke-width="17" opacity=".23" stroke-linejoin="bevel">
    <path transform="translate(55 13)" d="M0 68V10H31L44 22V34L34 44H0 M26 44L46 68"/>
    <path transform="translate(122 13)" d="M0 68V23L13 10H34L47 23V68 M0 47H47"/>
    <path transform="translate(187 13)" d="M0 10H34 M17 10V68 M0 68H34"/>
    <path transform="translate(240 13)" d="M0 68V10L45 68V10"/>
    <path transform="translate(306 13)" d="M0 10V68H44"/>
    <path transform="translate(366 13)" d="M0 10H34 M17 10V68 M0 68H34"/>
    <path transform="translate(419 13)" d="M0 68V10L45 68V10"/>
    <path transform="translate(486 13)" d="M45 10H0V68H45 M0 39H34"/>
  </g>
  <g fill="none" stroke="#0c151c" stroke-width="13" stroke-linejoin="bevel">
    <path transform="translate(55 13)" d="M0 68V10H31L44 22V34L34 44H0 M26 44L46 68"/>
    <path transform="translate(122 13)" d="M0 68V23L13 10H34L47 23V68 M0 47H47"/>
    <path transform="translate(187 13)" d="M0 10H34 M17 10V68 M0 68H34"/>
    <path transform="translate(240 13)" d="M0 68V10L45 68V10"/>
    <path transform="translate(306 13)" d="M0 10V68H44"/>
    <path transform="translate(366 13)" d="M0 10H34 M17 10V68 M0 68H34"/>
    <path transform="translate(419 13)" d="M0 68V10L45 68V10"/>
    <path transform="translate(486 13)" d="M45 10H0V68H45 M0 39H34"/>
  </g>
  <g fill="none" stroke="url(#tube)" stroke-width="8.5" stroke-linejoin="bevel">
    <path transform="translate(55 13)" d="M0 68V10H31L44 22V34L34 44H0 M26 44L46 68"/>
    <path transform="translate(122 13)" d="M0 68V23L13 10H34L47 23V68 M0 47H47"/>
    <path transform="translate(187 13)" d="M0 10H34 M17 10V68 M0 68H34"/>
    <path transform="translate(240 13)" d="M0 68V10L45 68V10"/>
    <path transform="translate(306 13)" d="M0 10V68H44"/>
    <path transform="translate(366 13)" d="M0 10H34 M17 10V68 M0 68H34"/>
    <path transform="translate(419 13)" d="M0 68V10L45 68V10"/>
    <path transform="translate(486 13)" d="M45 10H0V68H45 M0 39H34"/>
  </g>
  <g fill="none" stroke="url(#gold)" stroke-width="6">
    <path d="M21 35L10 51M33 48L19 69M579 35L568 51M591 48L577 69"/>
  </g>
</svg>
"""

static func texture() -> ImageTexture:
	var image := Image.new()
	if image.load_svg_from_string(ART) != OK:
		push_error("Could not rasterize the Rainline wordmark.")
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
