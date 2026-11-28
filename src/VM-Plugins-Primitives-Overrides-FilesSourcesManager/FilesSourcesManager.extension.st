Extension { #name : 'FilesSourcesManager' }

{ #category : '*VM-Plugins-Primitives-Overrides-FilesSourcesManager' }
FilesSourcesManager >> readStreamAtFileIndex: index atPosition: position ifPresent: presentBlock ifAbsent: absentBlock [
	"Override of Pharo's method (VM-Plugins-Primitives-Overrides-FilesSourcesManager): the buffer of the read-only stream is not discarded first (VMPrimitiveOverrides class>>#readStreamOf:files:queue:atFileIndex:atPosition:ifPresent:ifAbsent:, which takes the other steps of the code below): ZnBufferedReadStream>>#position: still discards it when position lies outside it, and the bytes inside it are those of the file, which is only appended to. Pharo's code below, unchanged, runs with VMPrimitiveOverrides hidden: true"

   | queue stream rofa result file |

	"This method is really ugly.
	It uses different readers over the same file that is beeing writing.
	This can lead to buffer problems.
	This should be rethougth to a better way.

	Maybe an unification of all the accesses using the same buffer could be nice."

	VMPrimitiveOverrides hidden ifFalse: [
		^ VMPrimitiveOverrides
			  readStreamOf: self
			  files: files
			  queue: readOnlyQueue
			  atFileIndex: index
			  atPosition: position
			  ifPresent: presentBlock
			  ifAbsent: absentBlock ].

  	queue := readOnlyQueue.
  	rofa := queue nextOrNil ifNil: [ self createReadOnlyFiles ].

   rofa ifNil: [ ^ absentBlock value ].

   stream := rofa at: index.
	stream ifNil: [ ^ absentBlock value ].

	file := files at: index.

   position > file size ifTrue: [
		self finishedReading: rofa from: queue.
		^ absentBlock value
	].

	"If the file has been flushed, I am discarding the readonly stream's buffer.
	This is to avoid a problem where the readOnly buffer is missing data that was in
	the writer buffer."
	file ensureWrittenPosition: position.

	"I am discarding the buffer of the readonly stream, because if not is out-of-sync."
	stream discardBuffer.

   stream position: position.
   result := presentBlock value: stream.

	self finishedReading: rofa from: queue.

    ^ result
]
