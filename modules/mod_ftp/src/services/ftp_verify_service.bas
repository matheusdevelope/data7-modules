Imports Collections
Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_error_info
Imports ftp_int64
Imports ftp_clock
Imports ftp_buffer
Imports ftp_byte_stream
Imports ftp_verify_options
Imports ftp_verify_result
Imports ftp_local_file_system
Imports ftp_engine
Imports ftp_session
Imports ftp_listing_service
Imports ftp_file_service

Namespace ftp_verify_service

   ' Integrity check without hashes and without downloading the file: compares the sizes, then reads a few byte
   ' windows (head, tail, evenly spaced and caller-chosen offsets such as resume seams) from the server and from
   ' the local file and compares them byte by byte. Works on any server that answers SIZE/LIST and REST.
   ' A match means "no difference in the compared ranges": check CoversWholeFile / LimitedByEngine in the result.
   ' Results are owned by the caller.
   Class FtpVerifyService
      Inherits TTObject

      Private _session As FtpSession
      Private _listing As FtpListingService
      Private _files As FtpFileService
      Private _localFs As FtpLocalFileSystem

      Sub New(pSession As FtpSession, pListing As FtpListingService, pFiles As FtpFileService, pLocalFs As FtpLocalFileSystem)
         MyBase.New()
         If Not Assigned(pLocalFs) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "Verify", "", FtpErrors.LocalFileSystemRequired())
         End If
         me._session = pSession
         me._listing = pListing
         me._files = pFiles
         me._localFs = pLocalFs
      End Sub

      ' pOptions may be Null (defaults: 8 windows of 64 KB).
      Function Verify(pLocalPath As String, pRemotePath As String, pOptions As FtpVerifyOptions) As FtpVerifyResult
         Dim ownsOptions As Boolean = Not Assigned(pOptions)
         Dim options As FtpVerifyOptions = pOptions
         If ownsOptions Then
            options = New FtpVerifyOptions()
         End If
         Dim result As FtpVerifyResult = Null
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            result = me.VerifyWith(pLocalPath, pRemotePath, options)
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            If ownsOptions Then
               options.Free()
            End If
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         If ownsOptions Then
            options.Free()
         End If
         Verify = result
      End Function

      Private Function VerifyWith(pLocalPath As String, pRemotePath As String, pOptions As FtpVerifyOptions) As FtpVerifyResult
         me._session.EnsureConnected("Verify")
         pOptions.Validate()
         Dim remotePath As String = me._listing.Resolve(pRemotePath)
         If Not me._localFs.FileExists(pLocalPath) Then
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "Verify", remotePath, FtpErrors.LocalFileNotFound(pLocalPath))
         End If
         Dim result As New FtpVerifyResult(pLocalPath, remotePath)
         Dim startTick As Long = FtpClock.Ticks()
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            me.RunPlan(pLocalPath, remotePath, pOptions, result)
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            result.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         result.ElapsedMs = FtpClock.ElapsedSince(startTick)
         VerifyWith = result
      End Function

      Private Sub RunPlan(pLocalPath As String, pRemotePath As String, pOptions As FtpVerifyOptions, pResult As FtpVerifyResult)
         pResult.LocalSize = me._localFs.FileSize(pLocalPath)
         pResult.RemoteSize = me._files.FileSize(pRemotePath)
         If pResult.LocalSize <> pResult.RemoteSize Then
            pResult.Matches = False
            pResult.Reason = "Size differs: local " & pResult.LocalSize.ToString() & " bytes, remote " & pResult.RemoteSize.ToString() & " bytes."
            Exit Sub
         End If
         If pResult.LocalSize <= 0 Then
            pResult.CoversWholeFile = True
            pResult.Reason = "Both files are empty."
            Exit Sub
         End If
         If Not me._session.Capabilities().SupportsStreaming Then
            Throw New FtpException(FtpErrorKind.NotSupported(), "Verify", pRemotePath, FtpErrors.VerifyNeedsStreaming(me._session.EngineName()))
         End If

         Dim offsets As StringList = me.PlanOffsets(pResult, pOptions, me._session.Capabilities().HasResume())
         Dim total As Int64 = pResult.LocalSize
         Dim position As Int64 = FtpInt64.Zero()
         Dim takeLen As Long = 0
         Dim outcome As Integer = 0
         Dim running As Boolean = True
         Dim i As Integer = 0
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            While running And (i < offsets.Count)
               position = FtpInt64.Parse(offsets.Strings(i))
               takeLen = FtpInt64.ChunkTake(total - position, pOptions.SampleSize)
               outcome = me.CompareSample(pLocalPath, pRemotePath, position, takeLen, pResult)
               If outcome = 0 Then
                  pResult.SamplesChecked = pResult.SamplesChecked + 1
               ElseIf outcome = 1 Then
                  pResult.Matches = False
                  running = False
               Else
                  pResult.LimitedByEngine = True
                  pResult.CoversWholeFile = False
                  running = False
               End If
               i = i + 1
            End While
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            offsets.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         offsets.Free()
         me.DescribeOutcome(pResult)
      End Sub

      ' Fills pResult.Reason when the comparison found no difference (mismatches describe themselves).
      Private Sub DescribeOutcome(pResult As FtpVerifyResult)
         If Not pResult.Matches Then
            Exit Sub
         End If
         If pResult.CoversWholeFile Then
            pResult.Reason = "All " & pResult.BytesCompared.ToString() & " bytes were compared and are identical."
         ElseIf pResult.LimitedByEngine Then
            pResult.Reason = "The server cannot seek (REST): only the first " & pResult.BytesCompared.ToString() & " bytes were compared and are identical."
         Else
            pResult.Reason = CStr(pResult.SamplesChecked) & " windows (" & pResult.BytesCompared.ToString() & " of " & pResult.LocalSize.ToString() & " bytes) were compared and are identical; the rest was not read."
         End If
      End Sub

      ' Start offsets (Int64 as text) of the windows to compare. Sets CoversWholeFile / LimitedByEngine on pResult.
      Private Function PlanOffsets(pResult As FtpVerifyResult, pOptions As FtpVerifyOptions, pCanSeek As Boolean) As StringList
         Dim plan As New StringList()
         Dim total As Int64 = pResult.LocalSize
         Dim size64 As Int64 = FtpInt64.FromLong(pOptions.SampleSize)
         Dim count64 As Int64 = FtpInt64.FromLong(pOptions.SampleCount)
         Dim span As Int64 = FtpInt64.Zero()
         Dim position As Int64 = FtpInt64.Zero()
         Dim half As Int64 = FtpInt64.FromLong(CInt(Int(pOptions.SampleSize / 2)))
         Dim i As Integer = 0
         If total <= size64 Then
            plan.Add("0")
            pResult.CoversWholeFile = True
            PlanOffsets = plan
            Exit Function
         End If
         If Not pCanSeek Then
            plan.Add("0")
            pResult.LimitedByEngine = True
            PlanOffsets = plan
            Exit Function
         End If
         If total <= size64 * count64 Then
            While position < total
               plan.Add(position.ToString())
               position = position + size64
            End While
            pResult.CoversWholeFile = True
            PlanOffsets = plan
            Exit Function
         End If
         span = total - size64
         plan.Add("0")
         For i = 1 To pOptions.SampleCount - 1
            me.AddUnique(plan, FtpInt64.Fraction(span, i, pOptions.SampleCount - 1).ToString())
         Next
         For i = 0 To pOptions.OffsetCount() - 1
            position = pOptions.OffsetAt(i)
            If position > half Then
               position = position - half
            Else
               position = FtpInt64.Zero()
            End If
            If position > span Then
               position = span
            End If
            me.AddUnique(plan, position.ToString())
         Next
         PlanOffsets = plan
      End Function

      Private Sub AddUnique(pList As StringList, pText As String)
         Dim i As Integer
         For i = 0 To pList.Count - 1
            If pList.Strings(i) = pText Then
               Exit Sub
            End If
         Next
         pList.Add(pText)
      End Sub

      ' Reads pLength bytes at pOffset from the server and from the local file and compares them.
      ' Returns 0 = identical, 1 = differs (result.MismatchOffset/Reason set), 2 = the server refused the offset.
      Private Function CompareSample(pLocalPath As String, pRemotePath As String, pOffset As Int64, pLength As Long, pResult As FtpVerifyResult) As Integer
         Dim engine As FtpEngine = me._session.Engine()
         Dim binaryMode As FtpTransferMode = FtpTransferMode.Binary()
         Dim remoteSource As FtpByteSource = Null
         Dim localSource As FtpByteSource = Null
         Dim remoteData As FtpBuffer = Null
         Dim localData As FtpBuffer = Null
         Dim outcome As Integer = 0
         Dim hadError As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Dim common As Long = 0
         Dim diffAt As Long = 0
         Dim scanning As Boolean = True
         Try
            If pOffset > 0 Then
               remoteSource = engine.OpenReadFrom(pRemotePath, binaryMode, pOffset)
            Else
               remoteSource = engine.OpenRead(pRemotePath, binaryMode)
            End If
            remoteData = me.ReadExactly(remoteSource, pLength)
            remoteSource.Free()
            remoteSource = Null
            If pOffset > 0 Then
               localSource = me._localFs.OpenReadFrom(pLocalPath, pOffset)
            Else
               localSource = me._localFs.OpenRead(pLocalPath)
            End If
            localData = me.ReadExactly(localSource, pLength)
            localSource.Free()
            localSource = Null
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            hadError = True
            If Assigned(remoteSource) Then
               remoteSource.Free()
            End If
            If Assigned(localSource) Then
               localSource.Free()
            End If
            If Assigned(remoteData) Then
               remoteData.Free()
            End If
            If Assigned(localData) Then
               localData.Free()
            End If
         End Try
         If hadError Then
            If (pOffset > 0) And errFtp And errKind.IsValue(FtpErrorKind.NotSupported()) Then
               CompareSample = 2
               Exit Function
            End If
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End If

         pResult.BytesCompared = pResult.BytesCompared + FtpInt64.FromLong(localData.Length)
         If remoteData.SameBytes(localData) Then
            outcome = 0
         Else
            outcome = 1
            common = remoteData.Length
            If localData.Length < common Then
               common = localData.Length
            End If
            While scanning
               If diffAt >= common Then
                  scanning = False
               ElseIf remoteData.ReadByte(diffAt) <> localData.ReadByte(diffAt) Then
                  scanning = False
               Else
                  diffAt = diffAt + 1
               End If
            End While
            pResult.MismatchOffset = pOffset + FtpInt64.FromLong(diffAt)
            pResult.Reason = "Bytes differ at offset " & pResult.MismatchOffset.ToString() & " (window starting at " & pOffset.ToString() & ")."
         End If
         remoteData.Free()
         localData.Free()
         CompareSample = outcome
      End Function

      ' Reads until pCount bytes were collected or the stream ends; extra bytes of the last read are dropped.
      ' The caller frees the returned buffer.
      Private Function ReadExactly(pSource As FtpByteSource, pCount As Long) As FtpBuffer
         Dim collected As New FtpBuffer(pCount)
         Dim chunk As New FtpBuffer(pCount)
         Dim got As Long = 0
         Dim takeCount As Long = 0
         Dim reachedEnd As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            While (collected.Length < pCount) And (Not reachedEnd)
               got = pSource.ReadInto(chunk)
               If got <= 0 Then
                  reachedEnd = True
               Else
                  takeCount = got
                  If collected.Length + takeCount > pCount Then
                     takeCount = pCount - collected.Length
                  End If
                  collected.Append(chunk, takeCount)
               End If
            End While
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            chunk.Free()
            collected.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         chunk.Free()
         ReadExactly = collected
      End Function

      Overrides Sub Dispose()
         me._session = Null
         me._listing = Null
         me._files = Null
         me._localFs = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
