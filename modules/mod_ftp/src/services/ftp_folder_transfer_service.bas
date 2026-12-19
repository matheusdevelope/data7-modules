Imports Collections
Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_error_info
Imports ftp_int64
Imports ftp_clock
Imports ftp_path
Imports ftp_item
Imports ftp_item_list
Imports ftp_list_options
Imports ftp_transfer_options
Imports ftp_transfer_job
Imports ftp_transfer_plan
Imports ftp_transfer_result
Imports ftp_transfer_report
Imports ftp_progress_tracker
Imports ftp_local_file_system
Imports ftp_session
Imports ftp_listing_service
Imports ftp_directory_service
Imports ftp_transfer_service

Namespace ftp_folder_transfer_service

   ' Recursive folder upload/download. The tree is scanned first (FtpTransferPlan) so progress has overall totals.
   ' Per-file failures are recorded in the report (and stop the run unless ContinueOnError); they are not thrown.
   ' Plans and reports are owned by the caller.
   Class FtpFolderTransferService
      Inherits TTObject

      Private _session As FtpSession
      Private _listing As FtpListingService
      Private _directories As FtpDirectoryService
      Private _transfers As FtpTransferService
      Private _localFs As FtpLocalFileSystem

      Sub New(pSession As FtpSession, pListing As FtpListingService, pDirectories As FtpDirectoryService, pTransfers As FtpTransferService, pLocalFs As FtpLocalFileSystem)
         MyBase.New()
         me._session = pSession
         me._listing = pListing
         me._directories = pDirectories
         me._transfers = pTransfers
         me._localFs = pLocalFs
      End Sub

      ' pOptions may be Null (defaults). pPattern filters file names; directories are always created.
      Function UploadFolder(pLocalRoot As String, pRemoteRoot As String, pOptions As FtpTransferOptions, pPattern As String = "*", pRecursive As Boolean = True) As FtpTransferReport
         me._session.EnsureConnected("UploadFolder")
         Dim plan As FtpTransferPlan = me.PlanUpload(pLocalRoot, pRemoteRoot, pPattern, pRecursive)
         UploadFolder = me.ExecutePlan(plan, pOptions)
         plan.Free()
      End Function

      Function DownloadFolder(pRemoteRoot As String, pLocalRoot As String, pOptions As FtpTransferOptions, pPattern As String = "*", pRecursive As Boolean = True) As FtpTransferReport
         me._session.EnsureConnected("DownloadFolder")
         Dim plan As FtpTransferPlan = me.PlanDownload(pRemoteRoot, pLocalRoot, pPattern, pRecursive)
         DownloadFolder = me.ExecutePlan(plan, pOptions)
         plan.Free()
      End Function

      Function PlanUpload(pLocalRoot As String, pRemoteRoot As String, pPattern As String, pRecursive As Boolean) As FtpTransferPlan
         Dim localRoot As String = me._localFs.NormalizePath(pLocalRoot)
         If Not me._localFs.DirectoryExists(localRoot) Then
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "UploadFolder", pRemoteRoot, FtpErrors.LocalFolderNotFound(localRoot))
         End If
         Dim remoteBase As String = me._listing.Resolve(pRemoteRoot)
         Dim plan As New FtpTransferPlan(FtpTransferDirection.Upload(), localRoot, remoteBase)
         plan.AddDirectory(remoteBase)
         Dim folders As StringList = me._localFs.ListDirectories(localRoot, pRecursive)
         Dim files As StringList = me._localFs.ListFiles(localRoot, pRecursive)
         Dim i As Integer
         Dim relative As String
         Dim localFile As String
         For i = 0 To folders.Count - 1
            relative = me._localFs.RelativePath(localRoot, folders.Strings(i))
            If relative <> "" Then
               plan.AddDirectory(FtpPath.Combine(remoteBase, FtpPath.FromLocalRelative(relative)))
            End If
         Next
         For i = 0 To files.Count - 1
            localFile = files.Strings(i)
            relative = me._localFs.RelativePath(localRoot, localFile)
            If (relative <> "") And FtpPath.MatchesPattern(me._localFs.NameOf(localFile), pPattern) Then
               plan.AddJob(New FtpTransferJob(localFile, FtpPath.Combine(remoteBase, FtpPath.FromLocalRelative(relative)), me._localFs.FileSize(localFile)))
            End If
         Next
         folders.Free()
         files.Free()
         PlanUpload = plan
      End Function

      Function PlanDownload(pRemoteRoot As String, pLocalRoot As String, pPattern As String, pRecursive As Boolean) As FtpTransferPlan
         Dim remoteBase As String = me._listing.Resolve(pRemoteRoot)
         If Not me._listing.DirectoryExists(remoteBase) Then
            Throw New FtpException(FtpErrorKind.NotFound(), "DownloadFolder", remoteBase, FtpErrors.RemoteNotFound(remoteBase))
         End If
         Dim localRoot As String = me._localFs.NormalizePath(pLocalRoot)
         Dim plan As New FtpTransferPlan(FtpTransferDirection.Download(), localRoot, remoteBase)
         plan.AddDirectory(localRoot)
         Dim listOptions As New FtpListOptions(pPattern, pRecursive)
         Dim entries As FtpItemList = me._listing.Search(remoteBase, listOptions)
         listOptions.Free()
         Dim i As Integer
         Dim entry As FtpItem
         Dim relative As String
         Dim localPath As String
         For i = 0 To entries.Count() - 1
            entry = entries.ItemAt(i)
            relative = FtpPath.RelativeTo(remoteBase, entry.FullPath)
            If relative <> "" Then
               localPath = me._localFs.Combine(localRoot, FtpPath.ToLocalRelative(relative))
               If entry.IsDirectory() Then
                  plan.AddDirectory(localPath)
               Else
                  plan.AddJob(New FtpTransferJob(localPath, entry.FullPath, entry.Size))
               End If
            End If
         Next
         entries.Free()
         PlanDownload = plan
      End Function

      Function ExecutePlan(pPlan As FtpTransferPlan, pOptions As FtpTransferOptions) As FtpTransferReport
         Dim ownsOptions As Boolean = Not Assigned(pOptions)
         Dim options As FtpTransferOptions = pOptions
         If ownsOptions Then
            options = New FtpTransferOptions()
         End If
         Dim report As New FtpTransferReport(pPlan.Direction, pPlan.LocalRoot, pPlan.RemoteRoot)
         Dim startTick As Long = FtpClock.Ticks()
         Dim isUpload As Boolean = pPlan.Direction.IsValue(FtpTransferDirection.Upload())
         Dim i As Integer
         Dim folder As String
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            options.Validate()
            For i = 0 To pPlan.Directories.Count - 1
               folder = pPlan.Directories.Strings(i)
               If isUpload Then
                  report.DirectoriesCreated = report.DirectoriesCreated + me._directories.MakeDirectories(folder)
               ElseIf Not me._localFs.DirectoryExists(folder) Then
                  me._localFs.EnsureDirectory(folder)
                  report.DirectoriesCreated = report.DirectoriesCreated + 1
               End If
            Next
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            If ownsOptions Then
               options.Free()
            End If
            report.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         me.RunJobs(pPlan, options, report, isUpload)
         report.ElapsedMs = FtpClock.ElapsedSince(startTick)
         If ownsOptions Then
            options.Free()
         End If
         ExecutePlan = report
      End Function

      Private Sub RunJobs(pPlan As FtpTransferPlan, pOptions As FtpTransferOptions, pReport As FtpTransferReport, pIsUpload As Boolean)
         Dim tracker As New FtpProgressTracker(pOptions)
         Dim overallDone As Int64 = FtpInt64.Zero()
         Dim running As Boolean = True
         Dim i As Integer = 0
         Dim job As FtpTransferJob
         Dim result As FtpTransferResult
         Dim failedKind As FtpErrorKind = Null
         Dim failedText As String = ""
         While running And (i < pPlan.JobCount())
            job = pPlan.JobAt(i)
            If me.CancelRequested(pOptions) Then
               result = New FtpTransferResult(pPlan.Direction, job.LocalPath, job.RemotePath)
               result.TotalBytes = job.Size
               result.Status = FtpTransferStatus.Cancelled()
               result.ErrorMessage = FtpErrors.TransferCancelled(job.RemotePath)
               pOptions.Control.MarkCancelled()
               pReport.Add(result)
               running = False
            Else
               tracker.SetBatch(i + 1, pPlan.JobCount(), overallDone, pPlan.TotalBytes())
               result = Null
               Try
                  If pIsUpload Then
                     result = me._transfers.UploadWith(job.LocalPath, job.RemotePath, pOptions, tracker)
                  Else
                     result = me._transfers.DownloadWith(job.RemotePath, job.LocalPath, pOptions, tracker)
                  End If
               Catch ex As Exception
                  failedText = ex.Message
                  If ex.ClassName() = "FtpException" Then
                     failedKind = FtpErrorInfo.KindFromText(failedText)
                  Else
                     failedKind = FtpErrorKind.Unknown()
                  End If
                  result = Null
               End Try
               If Not Assigned(result) Then
                  result = New FtpTransferResult(pPlan.Direction, job.LocalPath, job.RemotePath)
                  result.TotalBytes = job.Size
                  result.MarkFailed(failedKind, failedText)
                  If Not pOptions.ContinueOnError Then
                     running = False
                  End If
               ElseIf result.IsCancelled() Then
                  running = False
               End If
               If result.IsSkipped() Then
                  overallDone = overallDone + job.Size
               Else
                  overallDone = overallDone + result.BytesTransferred
               End If
               pReport.Add(result)
            End If
            i = i + 1
         End While
         tracker.Free()
      End Sub

      Private Function CancelRequested(pOptions As FtpTransferOptions) As Boolean
         If Assigned(pOptions.Control) Then
            CancelRequested = pOptions.Control.CancelRequested()
         Else
            CancelRequested = False
         End If
      End Function

      Overrides Sub Dispose()
         me._session = Null
         me._listing = Null
         me._directories = Null
         me._transfers = Null
         me._localFs = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
