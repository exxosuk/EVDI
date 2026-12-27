; EVDI by EXXOS, exxosforum.co.uk - changed for EVDI since December 2026, see CHANGELOG.md. From the MagiC VDI, (C) 1990-98 Sven & Wilfried Behne. GPLv3 (LICENSE); for what was added also ADDITIONAL_TERMS.md.
;the following addresses must remain unchanged:
;device_id  10
;wr_mode        60
;colors     20
;l_color        70
;l_udstyle  94
;t_color        100
;f_color        190
;f_style        194
;f_interior 192
;f_pointer  198

MAX_PTS           EQU 1024                        ;Maximale Anzahl der Koordinatenpaare in ptsin

;workstation attribute table (WK)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;

		RSSET 0
disp_addr1:    rs.l 1                             ; pointer to VDI dispatcher; called from VDI trap entry
disp_addr2:    rs.l 1                             ; pointer to actual driver-dispatcher
wk_handle:     rs.w 1                             ; workstation handle
driver_id:     rs.w 1                             ; device ID

; coordinate system
pixel_width:   rs.w 1                             ; width of a pixel in micro meter
pixel_height:  rs.w 1                             ; height of a pixel in micro meter
res_x:         rs.w 1                             ; raster width -1
res_y:         rs.w 1                             ; raster height -1
colors:        rs.w 1                             ; number of pens -1
res_ratio:     rs.w 1                             ; aspect ratio: <0: vertical shrink ; >0 vertical zoom
driver_type:   rs.b 1                             ; driver type (NVDI or GDOS)
               rs.b 1
driver_device: rs.w 1                             ; device (screen, printer, metafile or memory)
               rs.w 1
input_mode:    rs.b 1                             ; modi of input devices
               rs.b 1

;Notloesungen:
;Der Allzweckbuffer, Notloesung!
buffer_addr:   rs.l 1                             ; pointer to tmp buffer
buffer_len:    rs.l 1                             ; length of tmp buffer in bytes
bez_buffer:    rs.l 1                             ; bezier buffer from v_set_app_buf
bez_buf_len:   rs.l 1                             ; length of bezier buffer

; arrays for input coordinates
gdos_buffer:   rs.l 1                             ; buffer for gdos driver

; clip limits
clip_xmin:     rs.w 1                             ; minimum - x
clip_ymin:     rs.w 1                             ; minimum - y
clip_xmax:     rs.w 1                             ; maximum - x
clip_ymax:     rs.w 1                             ; maximum - y
wr_mode:       rs.w 1                             ; graphic mode
bez_on:        rs.w 1                             ; beziers on?
bez_qual:      rs.w 1                             ; bezier quality from 0-5
               rs.w 1
               rs.w 1
l_color:       rs.w 1                             ; line color
l_width:       rs.w 1                             ; line width
l_start:       rs.w 1                             ; line start
l_end:         rs.w 1                             ; line end
l_lastpix:     rs.w 1                             ; 1 = do not set last point
l_style:       rs.w 1                             ; line style
l_styles:      rs.w 6                             ; line patterns
l_udstyle:     rs.w 1                             ; user defined style
               rs.w 1
               rs.w 1

; text handling
t_color:       rs.w 1                             ; text color
               rs.b 3
t_mapping:     rs.b 1                             ; 0: use direct index 1: use t_asc_map
t_first_ade:   rs.w 1                             ; code of first charaacter
t_ades:        rs.w 1                             ; number of characters -1
t_space_index:   rs.w 1                           ; index for a space (delimiter for v_justified)
t_unknown_index: rs.w 1                           ; index for a unknown character
t_prop:        rs.b 1                             ; 1: font is proportional
t_grow:        rs.b 1                             ; -1: grow +1: shrink (bitmap-fonts only)
t_no_kern:     rs.w 1                             ; number of kerning pairs <0: kerning disabled
t_no_track:    rs.w 1                             ; number of track kern pairs
t_hor:         rs.w 1                             ; horizontal alignment
t_ver:         rs.w 1                             ; verical alignment
t_base:        rs.w 1                             ; topline<->baseline
t_half:        rs.w 1                             ; topline<->halfline
t_descent:     rs.w 1                             ; topline<->descent line
t_bottom:      rs.w 1                             ; topline<->bottom line
t_ascent:      rs.w 1                             ; topline<->ascent line
t_top:         rs.w 1                             ; topline<->topline
               rs.w 1
               rs.w 1
t_left_off:    rs.w 1                             ; left offset for italic
t_whole_off:   rs.w 1                             ; total widening for italic
t_thicken:     rs.w 1                             ; thickening for bold
t_uline:       rs.w 1                             ; thickness of underline
t_ulpos:       rs.w 1                             ; distance of underline to topline
t_width:       rs.w 1                             ; text width
t_height:      rs.w 1                             ; text height
t_cwidth:      rs.w 1                             ; cell width
t_cheight:     rs.w 1                             ; cell height
t_point_last:  rs.w 1                             ; last used point size
t_scale_width: rs.l 1                             ; width in 1/65536 pixel (relative) for character generation
t_scale_height:rs.l 1                             ; height in 1/65536 pixel for character generation
t_rotation:    rs.w 1                             ; text rotation
t_skew:        rs.w 1                             ; counter clockwise, in 1/10 degree
t_effects:     rs.w 1                             ; text effects
t_light_pct:   rs.w 1                             ; grey value
t_light_fill:  rs.l 1                             ; pointer to grey image for light text
t_plain:       rs.w 1                             ; EVDI: what kind of text, 0 not known (textfast.s, td_look)
t_plain_top:   rs.w 1                             ; EVDI: topline above the point given
t_glyphs:      rs.l 1                             ; EVDI: the letters for it, with their effects (text030.s, t3_look)
               rs.w 1

; pattern handling
f_color:       rs.w 1                             ; fill color
f_interior:    rs.w 1                             ; fill interior
f_style:       rs.w 1                             ; fill style
f_perimeter:   rs.w 1                             ; flag for rectangle outline
f_pointer:     rs.l 1                             ; pointer to current fill pattern
f_planes:      rs.w 1                             ; number of planes of pattern
f_fill0:       rs.l 1
f_fill1:       rs.l 1
f_fill2:       rs.l 1
f_fill3:       rs.l 1
f_spointer:    rs.l 1                             ; pointer to user defined fill pattern
f_splanes:     rs.w 1                             ; number of planes of user defined pattern
               rs.w 1
               rs.w 1

; marker handling
m_color:       rs.w 1                             ; marker color
m_type:        rs.w 1                             ; marker type
m_width:       rs.w 1                             ; marker width
m_height:      rs.w 1                             ; marker height
m_data:        rs.l 1                             ; pointer to marker data
r_fg_pixel:    rs.l 1
r_bg_pixel:    rs.l 1
t_number:      rs.w 1                             ; font number
t_font_type:   rs.b 1                             ; type of font
		       rs.b 1
t_bitmap_gdos: rs.w 1                             ; 1: bitmap fonts where embedded using GDOS
t_bitmap_fonts:rs.l 1                             ; pointer to more bitmap fonts
t_res_ptr1:    rs.l 1                             ; reserved
t_res_ptr2:    rs.l 1                             ; reserved
t_res_xyz1:    rs.w 1                             ; reserved

; pointer for vector fonts
t_pointer:     rs.b 0                             ; pointer to bitmap font
t_FONT_ptr:    rs.l 1                             ; pointer to current FONT structure for vector fonts
t_fonthdr:     rs.b 0                             ; pointer to current bitmap font
t_asc_map:     rs.l 1                             ; pointer to table ascii -> index
t_offtab:     rs.b 0                              ; pointer to offset table for bitmap fonts
t_BAT_ptr:     rs.l 1                             ; pointer to attribute table for vector fonts
t_image:     rs.b 0                               ; pointer to font data of bitmap fonts
t_bin_table:   rs.l 1                             ; pointer to fast access table for vector fonts
t_iwidth:      rs.w 1                             ; width of font data in bytes
t_iheight:     rs.w 1                             ; height of font data in lines

; temporary data for bitmap text
t_eff_thicken: rs.w 1                             ; widening from effects
t_act_line:    rs.w 1                             ; starting line number in text buffer
t_add_length:  rs.w 1                             ; additional length for v_justified
t_space_kind:  rs.w 1                             ; -1: per-character spacing
               rs.w 1

; dimensions for vector fonts
t_width32:     rs.l 1                             ; width in 1/65536 pixel (relative value)
t_height32:    rs.l 1                             ; height in 1/65536 pixel
t_point_width: rs.l 1                             ; width in 1/65536 pixel
t_point_height:rs.l 1                             ; height in 1/65536 pixel
t_track_index: rs.w 1                             ; number of track index
t_track_offset:rs.l 1                             ; offset between characters in 1/65536 pixel
t_left_off32:  rs.l 1                             ; left offset for italic
t_whole_off32: rs.l 1                             ; total widening for italic
t_thicken32:   rs.l 1                             ; thickening for bold
               rs.w 1
               rs.w 1
               rs.w 1
t_thicken_x:   rs.l 1                             ; x-part of string width
t_thicken_y:   rs.l 1                             ; y-part of string width
t_char_x:      rs.l 1                             ; x-part of string width
t_char_y:      rs.l 1                             ; y-part of string width
t_word_x:      rs.l 1                             ; x-part of string width
t_word_y:      rs.l 1                             ; y-part of string width
t_string_x:    rs.l 1                             ; x-part of string width
t_string_y:    rs.l 1                             ; y-part of string width
t_last_x:      rs.l 1                             ; x-part of width of last character
t_last_y:      rs.l 1                             ; y-part of width of last character
t_gtext_spacing:rs.w 1                            ; 1: use character widths as for v_gtext
t_xadd:        rs.w 1
t_yadd:        rs.w 1
t_buf_x1:      rs.w 1                             ; x1 of bitmap in text buffer
t_buf_x2:      rs.w 1                             ; x2 of bitmap in text buffer
               rs.w 1
               rs.w 1
               rs.w 1
               rs.w 1
               rs.w 1

; bitmap description
device_drvr:   rs.l 1                             ; pointer to device driver, or NULL
bitmap_drvr:   rs.l 1                             ; pointer to offscreen driver
               rs.w 1
bitmap_colors: rs.l 1
bitmap_planes: rs.w 1
bitmap_format: rs.w 1
bitmap_flags:  rs.w 1
bitmap_res1:   rs.w 1
bitmap_res2:   rs.w 1
bitmap_res3:   rs.w 1
               rs.b 4
bitmap_addr:   rs.l 1                             ; pointer to bitmap
bitmap_width:  rs.w 1                             ; bytes per line, or 0 for screen drivers
r_planes:      rs.w 1                             ; number of planes -1
bitmap_off_x:  rs.w 1                             ; x-offset for coordinates
bitmap_off_y:  rs.w 1                             ; y-offset for coordinates
bitmap_dx:     rs.w 1                             ; width of bitmap -1
bitmap_dy:     rs.w 1                             ; height of bitmap -1
bitmap_len:    rs.l 1                             ; length of bitmap in bytes

; raster operations
r_saddr:       rs.l 1                             ; src address
r_swidth:      rs.w 1                             ; bytes per src line
r_splanes:     rs.w 1                             ; no of src planes -1
r_splane_len:     rs.b 0                          ; length of a plane
r_snxtword:    rs.l 1                             ; alternative: distance to next word of same plane
               rs.b 8
r_daddr:       rs.l 1                             ; destination address
r_dwidth:      rs.w 1                             ; bytes per destination line
r_dplanes:     rs.w 1                             ; no of dst planes -1
r_dplane_len:     rs.b 0                          ; length of a plane
r_dnxtword:    rs.l 1                             ; alternative: distance to next word of same plane
               rs.b 8
r_fgcol:       rs.w 1                             ; foreground color
r_bgcol:       rs.w 1                             ; background color
r_wmode:       rs.w 1                             ; operation mode
               rs.l 1

; jump tables
p_fbox:        rs.l 1                             ; vector for filled rectangle
p_fline:       rs.l 1                             ; vector for filled line
p_hline:       rs.l 1                             ; vector for horizontal line
p_vline:       rs.l 1                             ; vector for vertical line
p_line:        rs.l 1                             ; vector for diagonal line
p_expblt:      rs.l 1                             ; vector for expanded bitblk transfer
p_bitblt:      rs.l 1                             ; vector for bitblk transfer
p_textblt:     rs.l 1                             ; vector for text blit
p_scanline:    rs.l 1                             ; vector for scanline (seedfill)
p_set_pixel:   rs.l 1
p_get_pixel:   rs.l 1
p_transform:   rs.l 1
p_set_pattern: rs.l 1
p_set_color_rgb:rs.l 1
p_get_color_rgb:rs.l 1
p_vdi_to_color:rs.l 1
p_color_to_vdi:rs.l 1
p_unknown1:    rs.l 1
               rs.l 2
p_gtext:       rs.l 1
p_escapes:     rs.l 1
               rs.w 4
wk_owner:      rs.l 1                             ; pointer to owning application
t_route:       rs.w 1                             ; EVDI: the way for v_gtext on a Falcon, 0 not known (quick030.s, qt_look)
               rs.w 1
t_q_op1:       rs.l 1                             ; EVDI: for the blitter, lines and operation: planes with a bit of the colour
t_q_op0:       rs.l 1                             ; EVDI: and without
t_q_bits:      rs.w 1                             ; EVDI: the colour, a bit for each plane
t_q_start:     rs.w 1                             ; EVDI: how the blitter is started
t_q_c2:        rs.l 1                             ; EVDI: the colour for the third and the fourth plane, a word each
t_q_c1:        rs.l 1                             ; EVDI: and for the first two (this order: quick030.s reads both at once)
WK_LENGTH:     rs.b 0
WK_LENGTH_300:     rs.b 0

WK_SIZE equ WK_LENGTH+(2*MAX_PTS)



f_saddr             EQU WK_LENGTH                 ;Hier wird das USER-DEF gespeichert

;color_map_ptr
;color_remap_ptr


