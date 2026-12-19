Imports mod_tobject
Imports ftp_enums
Imports ftp_int64
Imports ftp_path
Imports ftp_buffer
Imports ftp_item
Imports ftp_wininet_constants
Imports ftp_wininet_api

Namespace ftp_wininet_find_data_decoder

   ' Decodes a 320-byte WIN32_FIND_DATAA buffer into an engine-neutral FtpItem.
   Class FtpWinInetFindDataDecoder
      Inherits TTObject

      Shared Function Decode(pFindBuf As FtpBuffer, pParentFolder As String, pCodePage As Long) As FtpItem
         Dim attrs As Long = pFindBuf.ReadLong(FtpWinInetConstants.OffsetAttributes())
         Dim sizeHigh As Long = pFindBuf.ReadLong(FtpWinInetConstants.OffsetFileSizeHigh())
         Dim sizeLow As Long = pFindBuf.ReadLong(FtpWinInetConstants.OffsetFileSizeLow())
         Dim nameOffset As Long = FtpWinInetConstants.OffsetFileName()
         Dim nameBytes As Long = pFindBuf.ZeroTerminatedLength(nameOffset, FtpWinInetConstants.MaxPath())
         Dim entryName As String = ""
         If nameBytes > 0 Then
            entryName = pFindBuf.TextAt(nameOffset, nameBytes, pCodePage)
            If entryName = "" Then
               entryName = pFindBuf.TextAt(nameOffset, nameBytes, FtpBuffer.AnsiCodePage())
            End If
         End If

         Dim itemKind As FtpItemKind = FtpItemKind.File()
         Dim itemSize As Int64 = FtpInt64.Zero()
         If (attrs And FtpWinInetConstants.FileAttributeDirectory()) <> 0 Then
            itemKind = FtpItemKind.Directory()
         Else
            itemSize = FtpInt64.FromParts(sizeHigh, sizeLow)
         End If

         Dim fullPath As String = entryName
         If (entryName <> "") And (entryName <> ".") And (entryName <> "..") Then
            fullPath = FtpPath.Combine(pParentFolder, entryName)
         End If

         Dim decoded As New FtpItem(entryName, fullPath, itemKind, itemSize)
         Dim modified As TDateTime = 0
         If FtpWinInetApi.FileTimeToDateTime(pFindBuf.Pointer() + FtpWinInetConstants.OffsetLastWriteTime(), modified) Then
            decoded.ModifiedAt = modified
            decoded.HasModifiedAt = True
         End If
         decoded.RawInfo = "attr=" & CStr(attrs)
         Decode = decoded
      End Function

      ' Populates a 320-byte synthetic WIN32_FIND_DATAA buffer (used by unit tests without network).
      Shared Function BuildBuffer(pName As String, pIsDirectory As Boolean, pSizeHigh As Long, pSizeLow As Long, pCodePage As Long) As FtpBuffer
         Dim buf As New FtpBuffer(FtpWinInetConstants.FindDataSize())
         buf.Length = FtpWinInetConstants.FindDataSize()
         Dim attrs As Long = 128
         If pIsDirectory Then
            attrs = FtpWinInetConstants.FileAttributeDirectory()
         End If
         buf.WriteLong(FtpWinInetConstants.OffsetAttributes(), attrs)
         buf.WriteLong(FtpWinInetConstants.OffsetFileSizeHigh(), pSizeHigh)
         buf.WriteLong(FtpWinInetConstants.OffsetFileSizeLow(), pSizeLow)
         Dim written As Long = buf.WriteText(FtpWinInetConstants.OffsetFileName(), pName, pCodePage)
         buf.WriteByte(FtpWinInetConstants.OffsetFileName() + written, 0)
         buf.Length = FtpWinInetConstants.FindDataSize()
         BuildBuffer = buf
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
