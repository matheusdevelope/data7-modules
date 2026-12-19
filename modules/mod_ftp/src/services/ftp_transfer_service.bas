Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_error_info
Imports ftp_int64
Imports ftp_clock
Imports ftp_path
Imports ftp_byte_stream
Imports ftp_transfer_context
Imports ftp_transfer_options
Imports ftp_transfer_result
Imports ftp_progress_tracker
Imports ftp_chunk_pump
Imports ftp_local_file_system
Imports ftp_engine
Imports ftp_session
Imports ftp_listing_service
Imports ftp_directory_service

Namespace ftp_transfer_service

   ' Single-file upload/download. Streaming engines are pumped chunk by chunk here;
   ' other engines receive an FtpTransferContext and copy the whole file themselves.
   ' Cancellation returns a Cancelled result; failures throw FtpException. Results are owned by the caller.
   ' ResumePartial continues a smaller destination; MaxRetries reconnects and continues after transient failures.
   Class FtpTransferService
      Inherits TTObject

      Private _session As FtpSession
      Private _listing As FtpListingService
      Private _directories As FtpDirectoryService
      Private _localFs As FtpLocalFileSystem

      Sub New(pSession As FtpSession, pListing As FtpListingService, pDirectories As FtpDirectoryService, pLocalFs As FtpLocalFileSystem)
         MyBase.New()
         If Not Assigned(pLocalFs) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "Transfer", "", FtpErrors.LocalFileSystemRequired())
         End If
         me._session = pSession
         me._listing = pListing
         me._directories = pDirectories
         me._localFs = pLocalFs
      End Sub

      ' pOptions may be Null (defaults).
      Function Upload(pLocalPath As String, pRemotePath As String, pOptions As FtpTransferOptions) As FtpTransferResult
         Dim ownsOptions As Boolean = Not Assigned(pOptions)
         Dim options As FtpTransferOptions = pOptions
         If ownsOptions Then
            options = New FtpTransferOptions()
         End If
         Dim tracker As New FtpProgressTracker(options)
         Dim result As FtpTransferResult = Null
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            result = me.UploadWith(pLocalPath, pRemotePath, options, tracker)
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            tracker.Free()
            If ownsOptions Then
               options.Free()
            End If
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         tracker.Free()
         If ownsOptions Then
            options.Free()
         End If
         Upload = result
      End Function

      ' pOptions may be Null (defaults).
      Function Download(pRemotePath As String, pLocalPath As String, pOptions As FtpTransferOptions) As FtpTransferResult
         Dim ownsOptions As Boolean = Not Assigned(pOptions)
         Dim options As FtpTransferOptions = pOptions
         If ownsOptions Then
            options = New FtpTransferOptions()
         End If
         Dim tracker As New FtpProgressTracker(options)
         Dim result As FtpTransferResult = Null
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            result = me.DownloadWith(pRemotePath, pLocalPath, options, tracker)
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            tracker.Free()
            If ownsOptions Then
               options.Free()
            End If
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         tracker.Free()
         If ownsOptions Then
            options.Free()
         End If
         Download = result
      End Function

      ' Used by folder transfers, which share one tracker (batch progress) across files.
      Function UploadWith(pLocalPath As String, pRemotePath As String, pOptions As FtpTransferOptions, pTracker As FtpProgressTracker) As FtpTransferResult
         me._session.EnsureConnected("Upload")
         pOptions.Validate()
         Dim remotePath As String = me._listing.Resolve(pRemotePath)
         If Not me._localFs.FileExists(pLocalPath) Then
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "Upload", remotePath, FtpErrors.LocalFileNotFound(pLocalPath))
         End If
         Dim result As New FtpTransferResult(FtpTransferDirection.Upload(), pLocalPath, remotePath)
         result.TotalBytes = me._localFs.FileSize(pLocalPath)
         Dim offset As Int64 = FtpInt64.Zero()
         Dim partialSize As Int64 = FtpInt64.Zero()
         If pOptions.ResumePartial And me.CanResume(pOptions.Mode) Then
            partialSize = me.ExistingRemoteSize(remotePath)
            If (partialSize > 0) And (partialSize = result.TotalBytes) Then
               me.FinishWithoutTransfer(result, pTracker)
               UploadWith = result
               Exit Function
            End If
            If (partialSize > 0) And (partialSize < result.TotalBytes) Then
               offset = partialSize
            End If
         End If
         If (offset <= 0) And (Not pOptions.Overwrite.IsValue(FtpOverwritePolicy.Overwrite())) Then
            If me._listing.FileExists(remotePath) Then
               If pOptions.Overwrite.IsValue(FtpOverwritePolicy.Skip()) Then
                  result.Status = FtpTransferStatus.Skipped()
                  UploadWith = result
                  Exit Function
               End If
               result.Free()
               Throw New FtpException(FtpErrorKind.AlreadyExists(), "Upload", remotePath, FtpErrors.RemoteExists(remotePath))
            End If
         End If
         Dim parentPath As String = FtpPath.ParentOf(remotePath)
         If pOptions.EnsureRemoteDirectory And (parentPath <> "") And (parentPath <> "/") Then
            me._directories.MakeDirectories(parentPath)
         End If
         pTracker.SetChunkSize(pOptions.ChunkSize)
         pTracker.BeginFile(FtpTransferDirection.Upload(), pLocalPath, remotePath, result.TotalBytes)
         result.ResumedFrom = offset
         Dim context As New FtpTransferContext(pTracker, pOptions.Control, pOptions.Mode, pOptions.ChunkSize, pOptions.PumpMessages)
         context.ConfigureAdaptive(pOptions.AdaptiveChunk, pOptions.MinChunkSize, pOptions.MaxChunkSize, pOptions.ChunkTargetMs)
         Dim isDone As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            isDone = me.RunAttempts(True, pLocalPath, remotePath, pOptions, pTracker, context, result, offset)
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            context.Free()
            result.Free()
            If Not pOptions.KeepsPartial() Then
               me.DeleteRemoteQuietly(remotePath)
            End If
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         me.Conclude(result, isDone, context, pTracker)
         If (Not isDone) And (Not pOptions.KeepsPartial()) Then
            me.DeleteRemoteQuietly(remotePath)
         End If
         context.Free()
         UploadWith = result
      End Function

      Function DownloadWith(pRemotePath As String, pLocalPath As String, pOptions As FtpTransferOptions, pTracker As FtpProgressTracker) As FtpTransferResult
         me._session.EnsureConnected("Download")
         pOptions.Validate()
         Dim remotePath As String = me._listing.Resolve(pRemotePath)
         Dim result As New FtpTransferResult(FtpTransferDirection.Download(), pLocalPath, remotePath)
         Dim offset As Int64 = FtpInt64.Zero()
         Dim partialSize As Int64 = FtpInt64.Zero()
         If pOptions.ResumePartial And me.CanResume(pOptions.Mode) And me._localFs.FileExists(pLocalPath) Then
            result.TotalBytes = me.RemoteSizeOrZero(remotePath)
            partialSize = me._localFs.FileSize(pLocalPath)
            If (partialSize > 0) And (partialSize = result.TotalBytes) Then
               me.FinishWithoutTransfer(result, pTracker)
               DownloadWith = result
               Exit Function
            End If
            If (partialSize > 0) And (partialSize < result.TotalBytes) Then
               offset = partialSize
            End If
         End If
         If (offset <= 0) And (Not pOptions.Overwrite.IsValue(FtpOverwritePolicy.Overwrite())) Then
            If me._localFs.FileExists(pLocalPath) Then
               If pOptions.Overwrite.IsValue(FtpOverwritePolicy.Skip()) Then
                  result.Status = FtpTransferStatus.Skipped()
                  DownloadWith = result
                  Exit Function
               End If
               result.Free()
               Throw New FtpException(FtpErrorKind.AlreadyExists(), "Download", remotePath, FtpErrors.LocalExists(pLocalPath))
            End If
         End If
         If offset <= 0 Then
            result.TotalBytes = me.RemoteSizeOrZero(remotePath)
         End If
         Dim parentPath As String = me._localFs.ParentOf(pLocalPath)
         If pOptions.EnsureLocalDirectory And (parentPath <> "") Then
            me._localFs.EnsureDirectory(parentPath)
         End If
         pTracker.SetChunkSize(pOptions.ChunkSize)
         pTracker.BeginFile(FtpTransferDirection.Download(), pLocalPath, remotePath, result.TotalBytes)
         result.ResumedFrom = offset
         Dim context As New FtpTransferContext(pTracker, pOptions.Control, pOptions.Mode, pOptions.ChunkSize, pOptions.PumpMessages)
         context.ConfigureAdaptive(pOptions.AdaptiveChunk, pOptions.MinChunkSize, pOptions.MaxChunkSize, pOptions.ChunkTargetMs)
         Dim isDone As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            isDone = me.RunAttempts(False, pLocalPath, remotePath, pOptions, pTracker, context, result, offset)
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            context.Free()
            result.Free()
            If Not pOptions.KeepsPartial() Then
               me.DeleteLocalQuietly(pLocalPath)
            End If
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         me.Conclude(result, isDone, context, pTracker)
         If (Not isDone) And (Not pOptions.KeepsPartial()) Then
            me.DeleteLocalQuietly(pLocalPath)
         End If
         context.Free()
         DownloadWith = result
      End Function

      ' Runs the transfer, retrying transient failures up to pOptions.MaxRetries times (wait, reconnect,
      ' continue from the bytes already at the destination). True when completed, False when cancelled.
      ' Throws a fresh exception when the last attempt fails; the caller cleans up.
      Private Function RunAttempts(pUpload As Boolean, pLocalPath As String, pRemotePath As String, pOptions As FtpTransferOptions, pTracker As FtpProgressTracker, pContext As FtpTransferContext, pResult As FtpTransferResult, pOffset As Int64) As Boolean
         Dim offset As Int64 = pOffset
         Dim attempt As Integer = 0
         Dim finished As Boolean = False
         Dim isDone As Boolean = False
         Dim hadError As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Dim workDir As String = ""
         If pOptions.MaxRetries > 0 Then
            workDir = me.CurrentDirectoryOrEmpty()
         End If
         While Not finished
            attempt = attempt + 1
            pResult.Attempts = attempt
            If attempt = 1 Then
               pContext.Offset = offset
               pTracker.BeginAttempt(attempt, offset)
               me.MarkSeam(pResult, offset)
            End If
            hadError = False
            Try
               If attempt > 1 Then
                  me.Reconnect(workDir)
                  offset = me.RetryOffset(pUpload, pLocalPath, pRemotePath, pResult.TotalBytes, pOptions.Mode)
                  pContext.Offset = offset
                  pTracker.BeginAttempt(attempt, offset)
                  me.MarkSeam(pResult, offset)
               End If
               If pUpload Then
                  isDone = me.RunUpload(pLocalPath, pRemotePath, pContext, pResult, offset)
               Else
                  isDone = me.RunDownload(pRemotePath, pLocalPath, pContext, pResult, offset)
               End If
               finished = True
            Catch ex As Exception
               errFtp = (ex.ClassName() = "FtpException")
               errText = ex.Message
               errKind = FtpErrorInfo.KindFromText(errText)
               hadError = True
            End Try
            If hadError Then
               If Not me.ShouldRetry(errFtp, errKind, attempt, pOptions) Then
                  If errFtp Then
                     Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
                  Else
                     Throw New Exception(errText)
                  End If
               End If
               If Not me.WaitBeforeRetry(pOptions.RetryDelayMs, pContext) Then
                  pResult.BytesTransferred = pContext.Transferred()
                  isDone = False
                  finished = True
               End If
            End If
         End While
         RunAttempts = isDone
      End Function

      ' An attempt that continues the destination adds a seam; one that starts at byte 0 rewrites it, so seams reset.
      Private Sub MarkSeam(pResult As FtpTransferResult, pOffset As Int64)
         If pOffset <= 0 Then
            pResult.ClearSeams()
         ElseIf (pResult.TotalBytes <= 0) Or (pOffset < pResult.TotalBytes) Then
            pResult.AddSeam(pOffset)
         End If
      End Sub

      ' Transient failures (dropped connection, timeout, broken data transfer) are retried while attempts remain.
      Private Function ShouldRetry(pIsFtp As Boolean, pKind As FtpErrorKind, pAttempt As Integer, pOptions As FtpTransferOptions) As Boolean
         If (Not pIsFtp) Or (pAttempt > pOptions.MaxRetries) Then
            ShouldRetry = False
            Exit Function
         End If
         ShouldRetry = pKind.IsValue(FtpErrorKind.ConnectionFailed()) Or pKind.IsValue(FtpErrorKind.Timeout()) Or pKind.IsValue(FtpErrorKind.TransferFailed()) Or pKind.IsValue(FtpErrorKind.NotConnected())
      End Function

      ' False when the consumer cancels during the wait.
      Private Function WaitBeforeRetry(pDelayMs As Long, pContext As FtpTransferContext) As Boolean
         Dim startTick As Long = FtpClock.Ticks()
         Dim stopNow As Boolean = pContext.ShouldCancel()
         While (Not stopNow) And (FtpClock.ElapsedSince(startTick) < pDelayMs)
            FtpClock.SleepMs(50)
            stopNow = pContext.ShouldCancel()
         End While
         WaitBeforeRetry = Not stopNow
      End Function

      ' Reconnects for a retry attempt; Connect failures propagate as that attempt's error.
      Private Sub Reconnect(pWorkDir As String)
         me._session.Connect()
         If pWorkDir <> "" Then
            Try
               me._session.Engine().ChangeDirectory(pWorkDir)
            Catch ex As Exception
            End Try
         End If
      End Sub

      ' Bytes already at the destination after a failed attempt (0 when the engine cannot resume).
      Private Function RetryOffset(pUpload As Boolean, pLocalPath As String, pRemotePath As String, pTotal As Int64, pMode As FtpTransferMode) As Int64
         Dim doneBytes As Int64 = FtpInt64.Zero()
         If Not me.CanResume(pMode) Then
            RetryOffset = doneBytes
            Exit Function
         End If
         If pUpload Then
            doneBytes = me.ExistingRemoteSize(pRemotePath)
         ElseIf me._localFs.FileExists(pLocalPath) Then
            doneBytes = me._localFs.FileSize(pLocalPath)
         End If
         If (pTotal > 0) And (doneBytes > pTotal) Then
            doneBytes = FtpInt64.Zero()
         End If
         RetryOffset = doneBytes
      End Function

      Private Function CurrentDirectoryOrEmpty() As String
         Dim folder As String = ""
         Try
            folder = me._session.Engine().CurrentDirectory()
         Catch ex As Exception
            folder = ""
         End Try
         CurrentDirectoryOrEmpty = folder
      End Function

      ' Byte offsets are only meaningful in binary mode (ASCII converts line endings).
      Private Function CanResume(pMode As FtpTransferMode) As Boolean
         CanResume = me._session.Capabilities().HasResume() And me._session.Capabilities().SupportsFileSize And pMode.IsValue(FtpTransferMode.Binary())
      End Function

      ' The destination already holds the whole source (ResumePartial): nothing to send.
      Private Sub FinishWithoutTransfer(pResult As FtpTransferResult, pTracker As FtpProgressTracker)
         pTracker.BeginFile(pResult.Direction, pResult.LocalPath, pResult.RemotePath, pResult.TotalBytes)
         pResult.ResumedFrom = pResult.TotalBytes
         pResult.BytesTransferred = pResult.TotalBytes
         pResult.Status = FtpTransferStatus.Completed()
         pTracker.Finish(pResult.TotalBytes)
         pResult.ElapsedMs = pTracker.ElapsedMs()
      End Sub

      ' True when completed, False when cancelled. Sets result.BytesTransferred (pOffset included).
      Private Function RunUpload(pLocalPath As String, pRemotePath As String, pContext As FtpTransferContext, pResult As FtpTransferResult, pOffset As Int64) As Boolean
         Dim engine As FtpEngine = me._session.Engine()
         If Not engine.Capabilities().SupportsStreaming Then
            RunUpload = me.RunWholeFile(True, pLocalPath, pRemotePath, pContext, pResult)
            Exit Function
         End If
         Dim source As FtpByteSource = Null
         If pOffset > 0 Then
            source = me._localFs.OpenReadFrom(pLocalPath, pOffset)
         Else
            source = me._localFs.OpenRead(pLocalPath)
         End If
         Dim sink As FtpByteSink = Null
         Dim refused As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            If pOffset > 0 Then
               sink = engine.OpenWriteFrom(pRemotePath, pContext.Mode, pOffset)
            Else
               sink = engine.OpenWrite(pRemotePath, pContext.Mode)
            End If
         Catch exOpen As Exception
            errFtp = (exOpen.ClassName() = "FtpException")
            errText = exOpen.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            source.Free()
            refused = (pOffset > 0) And errFtp And errKind.IsValue(FtpErrorKind.NotSupported())
            If (Not refused) And errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            ElseIf Not refused Then
               Throw New Exception(errText)
            End If
         End Try
         If refused Then
            me.RestartFromZero(pContext, pResult)
            RunUpload = me.RunUpload(pLocalPath, pRemotePath, pContext, pResult, FtpInt64.Zero())
            Exit Function
         End If
         RunUpload = me.PumpStreams(source, sink, pContext, pResult, pOffset)
      End Function

      Private Function RunDownload(pRemotePath As String, pLocalPath As String, pContext As FtpTransferContext, pResult As FtpTransferResult, pOffset As Int64) As Boolean
         Dim engine As FtpEngine = me._session.Engine()
         If Not engine.Capabilities().SupportsStreaming Then
            RunDownload = me.RunWholeFile(False, pLocalPath, pRemotePath, pContext, pResult)
            Exit Function
         End If
         Dim source As FtpByteSource = Null
         Dim sink As FtpByteSink = Null
         Dim refused As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         If pOffset > 0 Then
            Try
               source = engine.OpenReadFrom(pRemotePath, pContext.Mode, pOffset)
            Catch exResume As Exception
               errFtp = (exResume.ClassName() = "FtpException")
               errText = exResume.Message
               errKind = FtpErrorInfo.KindFromText(errText)
               refused = errFtp And errKind.IsValue(FtpErrorKind.NotSupported())
               If (Not refused) And errFtp Then
                  Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
               ElseIf Not refused Then
                  Throw New Exception(errText)
               End If
            End Try
            If refused Then
               me.RestartFromZero(pContext, pResult)
               RunDownload = me.RunDownload(pRemotePath, pLocalPath, pContext, pResult, FtpInt64.Zero())
               Exit Function
            End If
         Else
            source = engine.OpenRead(pRemotePath, pContext.Mode)
         End If
         Try
            If pOffset > 0 Then
               sink = me._localFs.OpenAppend(pLocalPath)
            Else
               sink = me._localFs.OpenWrite(pLocalPath)
            End If
         Catch exOpen As Exception
            errFtp = (exOpen.ClassName() = "FtpException")
            errText = exOpen.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            source.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         RunDownload = me.PumpStreams(source, sink, pContext, pResult, pOffset)
      End Function

      ' The server refused the offset: the attempt continues as a full transfer.
      Private Sub RestartFromZero(pContext As FtpTransferContext, pResult As FtpTransferResult)
         pContext.Offset = FtpInt64.Zero()
         pResult.ResumedFrom = FtpInt64.Zero()
         pResult.ClearSeams()
      End Sub

      ' Copies and frees both streams (the sink is closed before returning, which finalizes uploads).
      Private Function PumpStreams(pSource As FtpByteSource, pSink As FtpByteSink, pContext As FtpTransferContext, pResult As FtpTransferResult, pOffset As Int64) As Boolean
         Dim pumper As New FtpChunkPump(pContext.ChunkSize)
         Dim isDone As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            isDone = pumper.Run(pSource, pSink, pContext)
         Catch exPump As Exception
            errFtp = (exPump.ClassName() = "FtpException")
            errText = exPump.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            pSink.Free()
            pSource.Free()
            pumper.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         pResult.BytesTransferred = pOffset + pumper.Transferred
         pumper.Free()
         pSink.Free()
         pSource.Free()
         PumpStreams = isDone
      End Function

      Private Function RunWholeFile(pUpload As Boolean, pLocalPath As String, pRemotePath As String, pContext As FtpTransferContext, pResult As FtpTransferResult) As Boolean
         Dim engine As FtpEngine = me._session.Engine()
         Dim wasStopped As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            If pUpload Then
               engine.UploadFile(pLocalPath, pRemotePath, pContext)
            Else
               engine.DownloadFile(pRemotePath, pLocalPath, pContext)
            End If
         Catch exWhole As Exception
            errFtp = (exWhole.ClassName() = "FtpException")
            errText = exWhole.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            If errFtp And errKind.IsValue(FtpErrorKind.Cancelled()) Then
               wasStopped = True
            ElseIf errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         If wasStopped Then
            pResult.BytesTransferred = pContext.Transferred()
            RunWholeFile = False
            Exit Function
         End If
         If pUpload Then
            pResult.BytesTransferred = pResult.TotalBytes
         Else
            pResult.BytesTransferred = me._localFs.FileSize(pLocalPath)
         End If
         RunWholeFile = True
      End Function

      Private Sub Conclude(pResult As FtpTransferResult, pCompleted As Boolean, pContext As FtpTransferContext, pTracker As FtpProgressTracker)
         If pCompleted Then
            pResult.Status = FtpTransferStatus.Completed()
            If pResult.TotalBytes <= 0 Then
               pResult.TotalBytes = pResult.BytesTransferred
            End If
         Else
            pResult.Status = FtpTransferStatus.Cancelled()
            pResult.ErrorMessage = FtpErrors.TransferCancelled(pResult.RemotePath)
            pContext.MarkCancelled()
         End If
         pTracker.Finish(pResult.BytesTransferred)
         pResult.ElapsedMs = pTracker.ElapsedMs()
      End Sub

      ' Remote file size when it exists, 0 when absent; connection/transfer errors propagate.
      Private Function ExistingRemoteSize(pRemotePath As String) As Int64
         If Not me._session.Capabilities().SupportsFileSize Then
            ExistingRemoteSize = FtpInt64.Zero()
            Exit Function
         End If
         Dim remoteSize As Int64 = FtpInt64.Zero()
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Dim hadFailure As Boolean = False
         Try
            remoteSize = me._session.Engine().FileSize(pRemotePath)
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            If errFtp And (errKind.IsValue(FtpErrorKind.NotFound()) Or errKind.IsValue(FtpErrorKind.NotSupported())) Then
               remoteSize = FtpInt64.Zero()
            Else
               hadFailure = True
            End If
         End Try
         If hadFailure Then
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End If
         ExistingRemoteSize = remoteSize
      End Function

      Private Function RemoteSizeOrZero(pRemotePath As String) As Int64
         Dim remoteSize As Int64 = FtpInt64.Zero()
         If me._session.Capabilities().SupportsFileSize Then
            Try
               remoteSize = me._session.Engine().FileSize(pRemotePath)
            Catch ex As Exception
               remoteSize = FtpInt64.Zero()
            End Try
         End If
         RemoteSizeOrZero = remoteSize
      End Function

      Private Sub DeleteRemoteQuietly(pRemotePath As String)
         Try
            me._session.Engine().DeleteFile(pRemotePath)
         Catch ex As Exception
         End Try
      End Sub

      Private Sub DeleteLocalQuietly(pLocalPath As String)
         Try
            me._localFs.DeleteFile(pLocalPath)
         Catch ex As Exception
         End Try
      End Sub

      Overrides Sub Dispose()
         me._session = Null
         me._listing = Null
         me._directories = Null
         me._localFs = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
