; EVDI by EXXOS, exxosforum.co.uk - changed for EVDI since December 2026, see CHANGELOG.md. From the MagiC VDI, (C) 1990-98 Sven & Wilfried Behne. GPLv3 (LICENSE); for what was added also ADDITIONAL_TERMS.md.
; color map tables

; convert VDI color index to pixel value
color_map_tab:    DC.B $00,$FF,$01,$02,$04,$06,$03,$05
                  DC.B $07,$08,$09,$0A,$0C,$0E,$0B,$0D
                  DC.B $10,$11,$12,$13,$14,$15,$16,$17
                  DC.B $18,$19,$1A,$1B,$1C,$1D,$1E,$1F
                  DC.B $20,$21,$22,$23,$24,$25,$26,$27
                  DC.B $28,$29,$2A,$2B,$2C,$2D,$2E,$2F
                  DC.B $30,$31,$32,$33,$34,$35,$36,$37
                  DC.B $38,$39,$3A,$3B,$3C,$3D,$3E,$3F
                  DC.B $40,$41,$42,$43,$44,$45,$46,$47
                  DC.B $48,$49,$4A,$4B,$4C,$4D,$4E,$4F
                  DC.B $50,$51,$52,$53,$54,$55,$56,$57
                  DC.B $58,$59,$5A,$5B,$5C,$5D,$5E,$5F
                  DC.B $60,$61,$62,$63,$64,$65,$66,$67
                  DC.B $68,$69,$6A,$6B,$6C,$6D,$6E,$6F
                  DC.B $70,$71,$72,$73,$74,$75,$76,$77
                  DC.B $78,$79,$7A,$7B,$7C,$7D,$7E,$7F
                  DC.B $80,$81,$82,$83,$84,$85,$86,$87
                  DC.B $88,$89,$8A,$8B,$8C,$8D,$8E,$8F
                  DC.B $90,$91,$92,$93,$94,$95,$96,$97
                  DC.B $98,$99,$9A,$9B,$9C,$9D,$9E,$9F
                  DC.B $A0,$A1,$A2,$A3,$A4,$A5,$A6,$A7
                  DC.B $A8,$A9,$AA,$AB,$AC,$AD,$AE,$AF
                  DC.B $B0,$B1,$B2,$B3,$B4,$B5,$B6,$B7
                  DC.B $B8,$B9,$BA,$BB,$BC,$BD,$BE,$BF
                  DC.B $C0,$C1,$C2,$C3,$C4,$C5,$C6,$C7
                  DC.B $C8,$C9,$CA,$CB,$CC,$CD,$CE,$CF
                  DC.B $D0,$D1,$D2,$D3,$D4,$D5,$D6,$D7
                  DC.B $D8,$D9,$DA,$DB,$DC,$DD,$DE,$DF
                  DC.B $E0,$E1,$E2,$E3,$E4,$E5,$E6,$E7
                  DC.B $E8,$E9,$EA,$EB,$EC,$ED,$EE,$EF
                  DC.B $F0,$F1,$F2,$F3,$F4,$F5,$F6,$F7
                  DC.B $F8,$F9,$FA,$FB,$FC,$FD,$FE,$0F

; comvert pixel value to VDO color index
color_remap_tab:  DC.B $00,$02,$03,$06,$04,$07,$05,$08
                  DC.B $09,$0A,$0B,$0E,$0C,$0F,$0D,$FF
                  DC.B $10,$11,$12,$13,$14,$15,$16,$17
                  DC.B $18,$19,$1A,$1B,$1C,$1D,$1E,$1F
                  DC.B $20,$21,$22,$23,$24,$25,$26,$27
                  DC.B $28,$29,$2A,$2B,$2C,$2D,$2E,$2F
                  DC.B $30,$31,$32,$33,$34,$35,$36,$37
                  DC.B $38,$39,$3A,$3B,$3C,$3D,$3E,$3F
                  DC.B $40,$41,$42,$43,$44,$45,$46,$47
                  DC.B $48,$49,$4A,$4B,$4C,$4D,$4E,$4F
                  DC.B $50,$51,$52,$53,$54,$55,$56,$57
                  DC.B $58,$59,$5A,$5B,$5C,$5D,$5E,$5F
                  DC.B $60,$61,$62,$63,$64,$65,$66,$67
                  DC.B $68,$69,$6A,$6B,$6C,$6D,$6E,$6F
                  DC.B $70,$71,$72,$73,$74,$75,$76,$77
                  DC.B $78,$79,$7A,$7B,$7C,$7D,$7E,$7F
                  DC.B $80,$81,$82,$83,$84,$85,$86,$87
                  DC.B $88,$89,$8A,$8B,$8C,$8D,$8E,$8F
                  DC.B $90,$91,$92,$93,$94,$95,$96,$97
                  DC.B $98,$99,$9A,$9B,$9C,$9D,$9E,$9F
                  DC.B $A0,$A1,$A2,$A3,$A4,$A5,$A6,$A7
                  DC.B $A8,$A9,$AA,$AB,$AC,$AD,$AE,$AF
                  DC.B $B0,$B1,$B2,$B3,$B4,$B5,$B6,$B7
                  DC.B $B8,$B9,$BA,$BB,$BC,$BD,$BE,$BF
                  DC.B $C0,$C1,$C2,$C3,$C4,$C5,$C6,$C7
                  DC.B $C8,$C9,$CA,$CB,$CC,$CD,$CE,$CF
                  DC.B $D0,$D1,$D2,$D3,$D4,$D5,$D6,$D7
                  DC.B $D8,$D9,$DA,$DB,$DC,$DD,$DE,$DF
                  DC.B $E0,$E1,$E2,$E3,$E4,$E5,$E6,$E7
                  DC.B $E8,$E9,$EA,$EB,$EC,$ED,$EE,$EF
                  DC.B $F0,$F1,$F2,$F3,$F4,$F5,$F6,$F7
                  DC.B $F8,$F9,$FA,$FB,$FC,$FD,$FE,$01
