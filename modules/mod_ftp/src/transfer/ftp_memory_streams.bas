Imports ftp_buffer
Imports ftp_byte_stream

Namespace ftp_memory_streams

   ' Reads sequentially from an FtpBuffer (tests, fakes, in-memory payloads).
   Class FtpMemorySource
      Inherits FtpByteSource

      Private _data As FtpBuffer
      Private _ownsData As Boolean
      Private _offset As Long

      Sub New(pData As FtpBuffer, pOwnsData As Boolean)
         MyBase.New()
         me._data = pData
         me._ownsData = pOwnsData
         me._offset = 0
      End Sub

      ' Moves the read position (resume); clamped to the data length.
      Sub SkipTo(pOffset As Long)
         Dim target As Long = pOffset
         If target < 0 Then
            target = 0
         End If
         If Assigned(me._data) Then
            If target > me._data.Length Then
               target = me._data.Length
            End If
         End If
         me._offset = target
      End Sub

      Overrides Function ReadInto(pBuffer As FtpBuffer) As Long
         Dim remaining As Long = 0
         If Assigned(me._data) Then
            remaining = me._data.Length - me._offset
         End If
         Dim amount As Long = pBuffer.Capacity()
         If remaining < amount Then
            amount = remaining
         End If
         If amount <= 0 Then
            pBuffer.Length = 0
            ReadInto = 0
            Exit Function
         End If
         pBuffer.CopyRange(me._data, me._offset, amount)
         me._offset = me._offset + amount
         ReadInto = amount
      End Function

      Overrides Sub Close()
         If me._ownsData And Assigned(me._data) Then
            me._data.Free()
         End If
         me._data = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

   ' Appends to an FtpBuffer owned by someone else (the caller keeps and frees the target).
   Class FtpMemorySink
      Inherits FtpByteSink

      Private _target As FtpBuffer

      Sub New(pTarget As FtpBuffer)
         MyBase.New()
         me._target = pTarget
      End Sub

      Overrides Sub WriteFrom(pBuffer As FtpBuffer, pCount As Long)
         If Assigned(me._target) Then
            me._target.Append(pBuffer, pCount)
         End If
      End Sub

      Overrides Sub Close()
         me._target = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
