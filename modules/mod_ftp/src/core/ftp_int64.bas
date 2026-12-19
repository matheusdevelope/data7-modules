Imports mod_tobject

' Int64 helpers: Long is 32-bit in Data7, so values cross through text.
Namespace ftp_int64

   Class FtpInt64
      Inherits TTObject

      Shared Function Zero() As Int64
         Dim zeroText As String = "0"
         Zero = zeroText.ToInt64()
      End Function

      Shared Function FromLong(pValue As Long) As Int64
         Dim valueText As String = CStr(pValue)
         FromLong = valueText.ToInt64()
      End Function

      Shared Function FromParts(pHigh As Long, pLow As Long) As Int64
         Dim baseText As String = "4294967296"
         Dim highText As String = CStr(pHigh)
         Dim lowText As String = CStr(pLow)
         Dim result As Int64 = baseText.ToInt64() * highText.ToInt64() + lowText.ToInt64()
         If pLow < 0 Then
            result = result + baseText.ToInt64()
         End If
         FromParts = result
      End Function

      ' Upper 32 bits of a non-negative value (Win32 high DWORD).
      Shared Function HighPart(pValue As Int64) As Long
         If pValue <= 0 Then
            HighPart = 0
            Exit Function
         End If
         HighPart = CInt(Int(FtpInt64.ToDouble(pValue) / 4294967296))
      End Function

      ' Lower 32 bits of a non-negative value as a signed Long (Win32 low DWORD).
      Shared Function LowPart(pValue As Int64) As Long
         If pValue <= 0 Then
            LowPart = 0
            Exit Function
         End If
         Dim whole As Double = FtpInt64.ToDouble(pValue)
         Dim high As Double = Int(whole / 4294967296)
         Dim low As Double = whole - high * 4294967296
         If low >= 2147483648 Then
            low = low - 4294967296
         End If
         LowPart = CInt(low)
      End Function

      ' Whole part of a non-negative Double (exact below 2^53) as Int64; values <= 0 give 0.
      Shared Function FromDouble(pValue As Double) As Int64
         If pValue <= 0 Then
            FromDouble = FtpInt64.Zero()
            Exit Function
         End If
         ' Int() works on 32-bit values: split first, floor only the 32-bit parts.
         Dim high As Double = Int(pValue / 4294967296)
         Dim low As Double = pValue - high * 4294967296
         If low >= 2147483648 Then
            low = low - 4294967296
         End If
         Dim highPart As Long = CInt(high)
         Dim lowPart As Long = CInt(Int(low))
         FromDouble = FtpInt64.FromParts(highPart, lowPart)
      End Function

      ' pTotal * pIndex / pCount rounded down (evenly spaced positions); 0 when pCount <= 0.
      Shared Function Fraction(pTotal As Int64, pIndex As Long, pCount As Long) As Int64
         If pCount <= 0 Then
            Fraction = FtpInt64.Zero()
            Exit Function
         End If
         Fraction = FtpInt64.FromDouble(FtpInt64.ToDouble(pTotal) * pIndex / pCount)
      End Function

      ' pValue as a Long when it fits in 0..2147483647 (memory sizes); clamped otherwise.
      Shared Function ToLong(pValue As Int64) As Long
         ToLong = FtpInt64.ClampToLong(FtpInt64.ToDouble(pValue))
      End Function

      Shared Function Text(pValue As Int64) As String
         Text = pValue.ToString()
      End Function

      Shared Function Parse(pText As String) As Int64
         Dim raw As String = Trim(pText)
         Dim parsed As Int64 = FtpInt64.Zero()
         If raw = "" Then
            Parse = parsed
            Exit Function
         End If
         Try
            parsed = raw.ToInt64()
         Catch ex As Exception
            parsed = FtpInt64.Zero()
         End Try
         Parse = parsed
      End Function

      Shared Function ToDouble(pValue As Int64) As Double
         ToDouble = CDbl(pValue.ToString())
      End Function

      Shared Function ClampToLong(pValue As Double) As Long
         If pValue >= 2147483647 Then
            ClampToLong = 2147483647
            Exit Function
         End If
         If pValue <= 0 Then
            ClampToLong = 0
            Exit Function
         End If
         ClampToLong = CInt(Int(pValue))
      End Function

      Shared Function Percent(pDone As Int64, pTotal As Int64) As Integer
         If pTotal <= 0 Then
            If pDone > 0 Then
               Percent = 100
            Else
               Percent = 0
            End If
            Exit Function
         End If
         Dim ratio As Double = FtpInt64.ToDouble(pDone) * 100 / FtpInt64.ToDouble(pTotal)
         Dim result As Integer = FtpInt64.ClampToLong(ratio)
         If result > 100 Then
            result = 100
         End If
         Percent = result
      End Function

      ' Smallest of pChunk and pRemaining, as a Long chunk length.
      Shared Function ChunkTake(pRemaining As Int64, pChunk As Long) As Long
         Dim chunk64 As Int64 = FtpInt64.FromLong(pChunk)
         If pRemaining < chunk64 Then
            ChunkTake = CInt(pRemaining.ToString())
         Else
            ChunkTake = pChunk
         End If
      End Function

      Shared Function BytesPerSecond(pBytes As Int64, pElapsedMs As Long) As Int64
         If pElapsedMs <= 0 Then
            BytesPerSecond = FtpInt64.Zero()
            Exit Function
         End If
         Dim rate As Double = FtpInt64.ToDouble(pBytes) * 1000 / pElapsedMs
         BytesPerSecond = FtpInt64.FromLong(FtpInt64.ClampToLong(rate))
      End Function

      ' Remaining seconds at the current rate; -1 when unknown.
      Shared Function EtaSeconds(pDone As Int64, pTotal As Int64, pRate As Int64) As Long
         If (pRate <= 0) Or (pTotal <= 0) Then
            EtaSeconds = -1
            Exit Function
         End If
         Dim remaining As Int64 = pTotal - pDone
         If remaining <= 0 Then
            EtaSeconds = 0
            Exit Function
         End If
         EtaSeconds = FtpInt64.ClampToLong(FtpInt64.ToDouble(remaining) / FtpInt64.ToDouble(pRate))
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
