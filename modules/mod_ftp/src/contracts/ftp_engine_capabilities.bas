Imports mod_tobject

Namespace ftp_engine_capabilities

   ' What an engine can do. Services consult these flags to pick a strategy or fail with NotSupported.
   Class FtpEngineCapabilities
      Inherits TTObject

      ' OpenRead/OpenWrite available (chunked transfer with progress and cancel handled by the core).
      SupportsStreaming As Boolean
      ' Whole-file UploadFile/DownloadFile report intermediate progress.
      SupportsProgress As Boolean
      ' Whole-file UploadFile/DownloadFile honour cancellation.
      SupportsCancel As Boolean
      SupportsMakeDirectory As Boolean
      SupportsRemoveDirectory As Boolean
      SupportsRename As Boolean
      SupportsFileSize As Boolean
      SupportsModifiedTime As Boolean
      SupportsTls As Boolean
      ' OpenReadFrom/OpenWriteFrom available (continue a partial transfer; needs SupportsStreaming).
      SupportsResume As Boolean

      Sub New()
         MyBase.New()
         me.SupportsStreaming = False
         me.SupportsProgress = False
         me.SupportsCancel = False
         me.SupportsMakeDirectory = True
         me.SupportsRemoveDirectory = True
         me.SupportsRename = True
         me.SupportsFileSize = True
         me.SupportsModifiedTime = False
         me.SupportsTls = False
         me.SupportsResume = False
      End Sub

      Sub New(pValue As FtpEngineCapabilities)
         MyBase.New()
         me.Assign(pValue)
      End Sub

      Sub Assign(pValue As FtpEngineCapabilities)
         If Assigned(pValue) Then
            me.SupportsStreaming = pValue.SupportsStreaming
            me.SupportsProgress = pValue.SupportsProgress
            me.SupportsCancel = pValue.SupportsCancel
            me.SupportsMakeDirectory = pValue.SupportsMakeDirectory
            me.SupportsRemoveDirectory = pValue.SupportsRemoveDirectory
            me.SupportsRename = pValue.SupportsRename
            me.SupportsFileSize = pValue.SupportsFileSize
            me.SupportsModifiedTime = pValue.SupportsModifiedTime
            me.SupportsTls = pValue.SupportsTls
            me.SupportsResume = pValue.SupportsResume
         End If
      End Sub

      Overrides Function Clone() As FtpEngineCapabilities
         Clone = New FtpEngineCapabilities(me)
      End Function

      ' Progress is available either through streaming or through the engine itself.
      Function HasProgress() As Boolean
         HasProgress = me.SupportsStreaming Or me.SupportsProgress
      End Function

      Function HasCancel() As Boolean
         HasCancel = me.SupportsStreaming Or me.SupportsCancel
      End Function

      Function HasResume() As Boolean
         HasResume = me.SupportsStreaming And me.SupportsResume
      End Function

      Overrides Function ToString() As String
         With me.BuildLogger("FtpEngineCapabilities")
            .PropStr("Streaming", CStr(me.SupportsStreaming))
            .PropStr("Progress", CStr(me.SupportsProgress))
            .PropStr("Cancel", CStr(me.SupportsCancel))
            .PropStr("MakeDirectory", CStr(me.SupportsMakeDirectory))
            .PropStr("RemoveDirectory", CStr(me.SupportsRemoveDirectory))
            .PropStr("Rename", CStr(me.SupportsRename))
            .PropStr("FileSize", CStr(me.SupportsFileSize))
            .PropStr("ModifiedTime", CStr(me.SupportsModifiedTime))
            .PropStr("Tls", CStr(me.SupportsTls))
            .PropStr("Resume", CStr(me.SupportsResume))
            ToString = .Text()
            .Free()
         End With
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
