Imports mod_tlist


Namespace mod_forms_image

   Class TFormsImage

      Private _alphabet As String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
      Private _src[] As Integer = []
      Private _dst[] As Integer = []
      Private _acc As Integer = 0
      Private _filled As Integer = 0

      Sub New()
         MyBase.New()
      End Sub

      ' Returns a button-ready BMP (24 bpp, 40-byte header, alpha flattened onto pBackground).
      ' pBackground is a COLORREF (RGB); -1 uses the top bar surface RGB(243, 243, 243).
      ' Input that is not a supported BMP (or is already canonical) is returned unchanged.
      Shared Function Normalize(pBase64 As String, pBackground As Integer = -1) As String
         Dim worker As TFormsImage = New TFormsImage()
         Dim flat As String = worker.Flatten(pBase64, pBackground)
         worker.Free()
         Normalize = flat
      End Function

      ' Single use: call on a fresh instance.
      Function Flatten(pBase64 As String, pBackground As Integer) As String
         Flatten = pBase64
         If Len(pBase64) < 80 Then
            Exit Function
         End If

         Dim background As Integer = pBackground
         If background < 0 Then
            background = RGB(243, 243, 243)
         End If
         Dim bgR As Integer = background And 255
         Dim bgG As Integer = (me._div(background, 256)) And 255
         Dim bgB As Integer = (me._div(background, 65536)) And 255

         ' Probe: decode only the 48-char header prefix (36 bytes) to decide cheaply.
         me._load(pBase64, 1, 48)
         If me._src.Length < 34 Then
            Exit Function
         End If
         If me._src[0] <> 66 Or me._src[1] <> 77 Then
            Exit Function
         End If

         Dim dataOffset As Integer = me._int32(10)
         Dim headerSize As Integer = me._int32(14)
         Dim srcW As Integer = me._int32(18)
         Dim srcH As Integer = me._int32(22)
         Dim srcBpp As Integer = me._int16(28)
         Dim srcComp As Integer = me._int32(30)

         If srcBpp = 24 And headerSize = 40 And srcComp = 0 Then
            Exit Function
         End If
         If headerSize < 40 Or srcW <= 0 Or srcH = 0 Then
            Exit Function
         End If

         Dim srcStride As Integer
         If srcBpp = 32 And (srcComp = 0 Or srcComp = 3) Then
            srcStride = srcW * 4
         ElseIf srcBpp = 24 And srcComp = 0 Then
            srcStride = (me._div(srcW * 3 + 3, 4)) * 4
         Else
            Exit Function
         End If

         me._load(pBase64, 49, Len(pBase64))
         me._flush()

         If srcBpp = 32 And srcComp = 3 Then
            If me._src[56] <> 255 Or me._src[59] <> 255 Or me._src[62] <> 255 Then
               Exit Function
            End If
         End If
         Dim absH As Integer = srcH
         If srcH < 0 Then
            absH = -srcH
         End If
         If dataOffset + srcStride * absH > me._src.Length Then
            Exit Function
         End If

         Dim dstStride As Integer = (me._div(srcW * 3 + 3, 4)) * 4
         Dim imageSize As Integer = dstStride * absH
         Dim iRow As Integer
         Dim iCol As Integer
         Dim iPad As Integer
         Dim srcRow As Integer
         Dim offset As Integer
         Dim valB As Integer
         Dim valG As Integer
         Dim valR As Integer
         Dim valA As Integer
         Dim hasAlpha As Boolean = False

         If srcBpp = 32 Then
            For iRow = 0 To absH - 1
               For iCol = 0 To srcW - 1
                  offset = dataOffset + iRow * srcStride + iCol * 4 + 3
                  If me._src[offset] > 0 Then
                     hasAlpha = True
                  End If
               Next
            Next
         End If

         me._dst.Push(66)
         me._dst.Push(77)
         me._put32(54 + imageSize)
         me._put32(0)
         me._put32(54)
         me._put32(40)
         me._put32(srcW)
         me._put32(absH)
         me._put16(1)
         me._put16(24)
         me._put32(0)
         me._put32(imageSize)
         me._put32(2835)
         me._put32(2835)
         me._put32(0)
         me._put32(0)

         For iRow = 0 To absH - 1
            If srcH > 0 Then
               srcRow = iRow
            Else
               srcRow = absH - 1 - iRow
            End If
            For iCol = 0 To srcW - 1
               If srcBpp = 32 Then
                  offset = dataOffset + srcRow * srcStride + iCol * 4
                  valB = me._src[offset]
                  valG = me._src[offset + 1]
                  valR = me._src[offset + 2]
                  valA = 255
                  If hasAlpha Then
                     valA = me._src[offset + 3]
                  End If
                  valB = me._blend(valB, bgB, valA)
                  valG = me._blend(valG, bgG, valA)
                  valR = me._blend(valR, bgR, valA)
               Else
                  offset = dataOffset + srcRow * srcStride + iCol * 3
                  valB = me._src[offset]
                  valG = me._src[offset + 1]
                  valR = me._src[offset + 2]
               End If
               me._dst.Push(valB)
               me._dst.Push(valG)
               me._dst.Push(valR)
            Next
            For iPad = 1 To dstStride - srcW * 3
               me._dst.Push(0)
            Next
         Next

         Flatten = me._encode()
      End Function

      Private Function _div(pValue As Integer, pDivisor As Integer) As Integer
         _div = Fix(pValue / pDivisor)
      End Function

      Private Function _blend(pColor As Integer, pBack As Integer, pAlpha As Integer) As Integer
         _blend = me._div(pColor * pAlpha + pBack * (255 - pAlpha) + 127, 255)
      End Function

      Private Function _int16(pIndex As Integer) As Integer
         _int16 = me._src[pIndex] + me._src[pIndex + 1] * 256
      End Function

      Private Function _int32(pIndex As Integer) As Integer
         Dim lowBits As Integer = me._src[pIndex] + me._src[pIndex + 1] * 256 + me._src[pIndex + 2] * 65536
         Dim highByte As Integer = me._src[pIndex + 3]
         If highByte >= 128 Then
            _int32 = lowBits + (highByte - 256) * 16777216
         Else
            _int32 = lowBits + highByte * 16777216
         End If
      End Function

      Private Sub _put16(pValue As Integer)
         me._dst.Push(pValue And 255)
         me._dst.Push((me._div(pValue, 256)) And 255)
      End Sub

      Private Sub _put32(pValue As Integer)
         me._dst.Push(pValue And 255)
         me._dst.Push((me._div(pValue, 256)) And 255)
         me._dst.Push((me._div(pValue, 65536)) And 255)
         me._dst.Push((me._div(pValue, 16777216)) And 255)
      End Sub

      Private Function _sextet(pCode As Integer) As Integer
         If pCode >= 65 And pCode <= 90 Then
            _sextet = pCode - 65
            Exit Function
         End If
         If pCode >= 97 And pCode <= 122 Then
            _sextet = pCode - 71
            Exit Function
         End If
         If pCode >= 48 And pCode <= 57 Then
            _sextet = pCode + 4
            Exit Function
         End If
         If pCode = 43 Or pCode = 45 Then
            _sextet = 62
            Exit Function
         End If
         If pCode = 47 Or pCode = 95 Then
            _sextet = 63
            Exit Function
         End If
         _sextet = -1
      End Function

      ' Incremental decode of chars pFrom..pTo (1-based); state persists in _acc/_filled.
      Private Sub _load(pBase64 As String, pFrom As Integer, pTo As Integer)
         Dim i As Integer
         Dim ch As String
         Dim sixBits As Integer
         For i = pFrom To pTo
            ch = Mid(pBase64, i, 1)
            sixBits = me._sextet(CInt(Asc(ch.LastChar())))
            If sixBits >= 0 Then
               me._acc = me._acc * 64 + sixBits
               me._filled = me._filled + 1
               If me._filled = 4 Then
                  me._src.Push(me._div(me._acc, 65536))
                  me._src.Push((me._div(me._acc, 256)) And 255)
                  me._src.Push(me._acc And 255)
                  me._acc = 0
                  me._filled = 0
               End If
            End If
         Next
      End Sub

      Private Sub _flush()
         If me._filled = 3 Then
            me._src.Push(me._div(me._acc, 1024))
            me._src.Push((me._div(me._acc, 4)) And 255)
         ElseIf me._filled = 2 Then
            me._src.Push(me._div(me._acc, 16))
         End If
         me._acc = 0
         me._filled = 0
      End Sub
      Private Function _encode() As String
         Dim total As Integer = me._dst.Length
         Dim i As Integer
         Dim remain As Integer
         Dim byte0 As Integer
         Dim byte1 As Integer
         Dim byte2 As Integer
         Dim block As Integer
         Dim ch As String
         Dim result As String = ""
         For i = 0 To total - 1 Step 3
            remain = total - i
            byte0 = me._dst[i]
            byte1 = 0
            byte2 = 0
            If remain > 1 Then
               byte1 = me._dst[i + 1]
            End If
            If remain > 2 Then
               byte2 = me._dst[i + 2]
            End If
            block = byte0 * 65536 + byte1 * 256 + byte2
            ch = Mid(me._alphabet, (me._div(block, 262144)) + 1, 1)
            result = result & ch
            ch = Mid(me._alphabet, ((me._div(block, 4096)) And 63) + 1, 1)
            result = result & ch
            If remain > 1 Then
               ch = Mid(me._alphabet, ((me._div(block, 64)) And 63) + 1, 1)
            Else
               ch = "="
            End If
            result = result & ch
            If remain > 2 Then
               ch = Mid(me._alphabet, (block And 63) + 1, 1)
            Else
               ch = "="
            End If
            result = result & ch
         Next
         _encode = result
      End Function

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
