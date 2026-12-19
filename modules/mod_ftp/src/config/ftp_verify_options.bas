Imports Collections
Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_int64
Imports ftp_transfer_result

Namespace ftp_verify_options

   ' Options for FtpClient.Verify: which byte ranges of the remote file are read back and compared with the local file.
   ' The plan always reads the first and the last SampleSize bytes, then SampleCount - 2 evenly spaced windows,
   ' then one window centered on every offset added with AddOffset / AddSeamsOf (the seams of a resumed transfer).
   ' When SampleSize * SampleCount covers the whole file, every byte is compared.
   Class FtpVerifyOptions
      Inherits TTObject

      ' Bytes compared per window.
      SampleSize As Long
      ' Windows read in total (head and tail included).
      SampleCount As Integer
      Private _offsets As StringList

      ' Largest SampleSize accepted by Validate (16 MB).
      Shared Function HardMaxSampleSize() As Long
         HardMaxSampleSize = 16777216
      End Function

      Shared Function HardMaxSampleCount() As Integer
         HardMaxSampleCount = 1024
      End Function

      Sub New()
         MyBase.New()
         me.Defaults()
      End Sub

      ' Copy constructor; pValue = Null gives the defaults.
      Sub New(pValue As FtpVerifyOptions)
         MyBase.New()
         me.Defaults()
         me.Assign(pValue)
      End Sub

      Sub Defaults()
         me.SampleSize = 65536
         me.SampleCount = 8
         If Not Assigned(me._offsets) Then
            me._offsets = New StringList()
         End If
         me._offsets.Clear()
      End Sub

      Sub Assign(pValue As FtpVerifyOptions)
         If Assigned(pValue) Then
            me.SampleSize = pValue.SampleSize
            me.SampleCount = pValue.SampleCount
            me._offsets.Clear()
            Dim i As Integer
            For i = 0 To pValue.OffsetCount() - 1
               me._offsets.Add(pValue.OffsetAt(i).ToString())
            Next
         End If
      End Sub

      ' Adds a window centered on byte pOffset (clamped inside the file).
      Sub AddOffset(pOffset As Int64)
         me._offsets.Add(pOffset.ToString())
      End Sub

      ' Adds one window per seam of a resumed or retried transfer (pResult may be Null).
      Sub AddSeamsOf(pResult As FtpTransferResult)
         If Not Assigned(pResult) Then
            Exit Sub
         End If
         Dim i As Integer
         For i = 0 To pResult.SeamCount() - 1
            me.AddOffset(pResult.SeamAt(i))
         Next
      End Sub

      Function OffsetCount() As Integer
         OffsetCount = me._offsets.Count
      End Function

      Function OffsetAt(pIndex As Integer) As Int64
         OffsetAt = FtpInt64.Parse(me._offsets.Strings(pIndex))
      End Function

      Overrides Function Clone() As FtpVerifyOptions
         Clone = New FtpVerifyOptions(me)
      End Function

      Sub Validate()
         If (me.SampleSize < 1) Or (me.SampleSize > FtpVerifyOptions.HardMaxSampleSize()) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "VerifyOptions", "", FtpErrors.VerifySampleSizeInvalid(me.SampleSize))
         End If
         If (me.SampleCount < 1) Or (me.SampleCount > FtpVerifyOptions.HardMaxSampleCount()) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "VerifyOptions", "", FtpErrors.VerifySampleCountInvalid(me.SampleCount))
         End If
      End Sub

      Overrides Sub Dispose()
         If Assigned(me._offsets) Then
            me._offsets.Free()
            me._offsets = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
