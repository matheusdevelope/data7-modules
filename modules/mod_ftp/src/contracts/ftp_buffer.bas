Imports mod_tobject
Imports ftp_kernel32_api

' Native heap memory block. Binary safe: bytes never pass through Data7 strings.
' Engines receive Pointer() for Declare calls (ByVal ... As Long).
Namespace ftp_buffer

   Class FtpBuffer
      Inherits TTObject

      Private _ptr As Long
      Private _capacity As Long

      ' Number of valid bytes, starting at offset 0.
      Length As Long

      Sub New(pCapacity As Long)
         MyBase.New()
         me._capacity = pCapacity
         If me._capacity < 1 Then
            me._capacity = 1
         End If
         me._ptr = FtpKernel32.Alloc(me._capacity)
         If me._ptr = 0 Then
            Throw New Exception("FtpBuffer could not allocate " & CStr(pCapacity) & " bytes.")
         End If
         me.Length = 0
      End Sub

      Shared Function Utf8CodePage() As Long
         Utf8CodePage = 65001
      End Function

      Shared Function AnsiCodePage() As Long
         AnsiCodePage = 0
      End Function

      ' Encodes pText as a zero-terminated byte string; Length excludes the terminator.
      Shared Function FromText(pText As String, pCodePage As Long) As FtpBuffer
         Dim needed As Long = FtpKernel32.EncodedLength(pText, pCodePage)
         Dim buf As New FtpBuffer(needed + 1)
         If needed > 0 Then
            buf.Length = FtpKernel32.EncodeText(pText, pCodePage, buf.Pointer(), needed)
         End If
         FromText = buf
      End Function

      Function Pointer() As Long
         Pointer = me._ptr
      End Function

      Function Capacity() As Long
         Capacity = me._capacity
      End Function

      Sub EnsureCapacity(pCapacity As Long)
         If pCapacity <= me._capacity Then
            Exit Sub
         End If
         Dim grown As Long = me._capacity * 2
         If grown < pCapacity Then
            grown = pCapacity
         End If
         Dim moved As Long = FtpKernel32.Realloc(me._ptr, grown)
         If moved = 0 Then
            Throw New Exception("FtpBuffer could not grow to " & CStr(grown) & " bytes.")
         End If
         me._ptr = moved
         me._capacity = grown
      End Sub

      Sub Clear()
         me.Length = 0
      End Sub

      ' Appends pCount bytes from pSource (starting at its offset 0).
      Sub Append(pSource As FtpBuffer, pCount As Long)
         If (Not Assigned(pSource)) Or (pCount <= 0) Then
            Exit Sub
         End If
         me.AppendPointer(pSource.Pointer(), pCount)
      End Sub

      Sub AppendPointer(pSrc As Long, pCount As Long)
         If pCount <= 0 Then
            Exit Sub
         End If
         me.EnsureCapacity(me.Length + pCount)
         FtpKernel32.Copy(me._ptr + me.Length, pSrc, pCount)
         me.Length = me.Length + pCount
      End Sub

      ' Replaces the content with pCount bytes of pSource starting at pOffset.
      Sub CopyRange(pSource As FtpBuffer, pOffset As Long, pCount As Long)
         me.Length = 0
         If (Not Assigned(pSource)) Or (pCount <= 0) Then
            Exit Sub
         End If
         me.EnsureCapacity(pCount)
         FtpKernel32.Copy(me._ptr, pSource.Pointer() + pOffset, pCount)
         me.Length = pCount
      End Sub

      Function ReadLong(pOffset As Long) As Long
         ReadLong = FtpKernel32.ReadLong(me._ptr + pOffset)
      End Function

      Function ReadByte(pOffset As Long) As Long
         ReadByte = FtpKernel32.ReadByte(me._ptr + pOffset)
      End Function

      Sub WriteLong(pOffset As Long, pValue As Long)
         me.EnsureCapacity(pOffset + 4)
         FtpKernel32.WriteLong(me._ptr + pOffset, pValue)
         If me.Length < pOffset + 4 Then
            me.Length = pOffset + 4
         End If
      End Sub

      Sub WriteByte(pOffset As Long, pValue As Long)
         me.EnsureCapacity(pOffset + 1)
         FtpKernel32.WriteByte(me._ptr + pOffset, pValue)
         If me.Length < pOffset + 1 Then
            me.Length = pOffset + 1
         End If
      End Sub

      ' Writes encoded text at pOffset (no terminator); returns the byte count.
      Function WriteText(pOffset As Long, pText As String, pCodePage As Long) As Long
         Dim needed As Long = FtpKernel32.EncodedLength(pText, pCodePage)
         If needed <= 0 Then
            WriteText = 0
            Exit Function
         End If
         me.EnsureCapacity(pOffset + needed)
         Dim written As Long = FtpKernel32.EncodeText(pText, pCodePage, me._ptr + pOffset, needed)
         If me.Length < pOffset + written Then
            me.Length = pOffset + written
         End If
         WriteText = written
      End Function

      Function TextAt(pOffset As Long, pBytes As Long, pCodePage As Long) As String
         TextAt = FtpKernel32.DecodeText(me._ptr + pOffset, pBytes, pCodePage)
      End Function

      Function ToText(pCodePage As Long) As String
         ToText = me.TextAt(0, me.Length, pCodePage)
      End Function

      ' Byte count until the first zero byte (or pMax), starting at pOffset.
      Function ZeroTerminatedLength(pOffset As Long, pMax As Long) As Long
         Dim n As Long = 0
         While n < pMax
            If FtpKernel32.ReadByte(me._ptr + pOffset + n) = 0 Then
               Exit While
            End If
            n = n + 1
         End While
         ZeroTerminatedLength = n
      End Function

      Function SameBytes(pOther As FtpBuffer) As Boolean
         If Not Assigned(pOther) Then
            SameBytes = False
            Exit Function
         End If
         If pOther.Length <> me.Length Then
            SameBytes = False
            Exit Function
         End If
         SameBytes = FtpKernel32.SameBytes(me._ptr, pOther.Pointer(), me.Length)
      End Function

      Overrides Function ToString() As String
         ToString = "FtpBuffer(" & CStr(me.Length) & "/" & CStr(me._capacity) & ")"
      End Function

      Overrides Sub Dispose()
         FtpKernel32.Release(me._ptr)
         me._ptr = 0
         me._capacity = 0
         me.Length = 0
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
