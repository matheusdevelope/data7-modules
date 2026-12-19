Imports Collections
Imports mod_tobject
Imports mod_tlist
Imports ftp_enums
Imports ftp_int64
Imports ftp_transfer_job

Namespace ftp_transfer_plan

   ' Pre-scanned folder transfer: directories to create and files to copy, with totals for aggregate progress.
   Class FtpTransferPlan
      Inherits TTObject

      Direction As FtpTransferDirection
      LocalRoot As String
      RemoteRoot As String
      ' Destination directories (remote for upload, local for download), parents first.
      Directories As StringList
      Private _jobs As TTList<FtpTransferJob>
      Private _totalBytes As Int64

      Sub New(pDirection As FtpTransferDirection, pLocalRoot As String, pRemoteRoot As String)
         MyBase.New()
         me.Direction = pDirection
         me.LocalRoot = pLocalRoot
         me.RemoteRoot = pRemoteRoot
         me.Directories = New StringList()
         me._jobs = New TTList<FtpTransferJob>()
         me._totalBytes = FtpInt64.Zero()
      End Sub

      Sub AddDirectory(pPath As String)
         If me.Directories.IndexOf(pPath) < 0 Then
            me.Directories.Add(pPath)
         End If
      End Sub

      Sub AddJob(pJob As FtpTransferJob)
         If Assigned(pJob) Then
            me._jobs.Push(pJob)
            me._totalBytes = me._totalBytes + pJob.Size
         End If
      End Sub

      Function JobCount() As Integer
         JobCount = me._jobs.Length
      End Function

      Function JobAt(pIndex As Integer) As FtpTransferJob
         JobAt = me._jobs.Take(pIndex)
      End Function

      Function TotalBytes() As Int64
         TotalBytes = me._totalBytes
      End Function

      Overrides Function ToString() As String
         With me.BuildLogger("FtpTransferPlan")
            .PropStr("Direction", me.Direction.AsString)
            .PropStr("LocalRoot", me.LocalRoot)
            .PropStr("RemoteRoot", me.RemoteRoot)
            .PropStr("Directories", CStr(me.Directories.Count))
            .PropStr("Files", CStr(me._jobs.Length))
            .PropStr("TotalBytes", me._totalBytes.ToString())
            ToString = .Text()
            .Free()
         End With
      End Function

      Overrides Sub Dispose()
         me.Direction = Null
         If Assigned(me.Directories) Then
            me.Directories.Free()
            me.Directories = Null
         End If
         If Assigned(me._jobs) Then
            me._jobs.Free()
            me._jobs = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
