"
I check the overrides of the reading of sources: `readStreamAtFileIndex:atPosition:ifPresent:ifAbsent:` of `SourceFileArray` (Pharo 12 and 13) or `FilesSourcesManager` (Pharo 14 and later), which keeps the buffer of the read-only stream, and `SourceFile>>#getPreambleAt:`, which looks for the `$!` in the buffer. What they answer, and where `getPreambleAt:` leaves the stream, is compared with Pharo's code, which they run with `VMPrimitiveOverrides hidden: true`: on methods of the image, read in several orders; on methods compiled into a new class, the `.changes` file growing between the reads, with flushing on and deferred; on files of a sources manager of my own, where whole chunks, chunks in two parts and long chunks are appended between the reads, and the answers of my manager are compared with those of a second manager on the same files, which runs Pharo's code; and on every position of generated files, through buffers of several sizes.
"
Class {
	#name : 'VMPrimitiveOverridesSourcesTest',
	#superclass : 'TestCase',
	#instVars : [
		'classFactory',
		'directory',
		'openFiles',
		'managers'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> answer: aBlock [
	"What aBlock answers, with its class, or the class of the error it signals"

	^ [
	  | answer |
	  answer := aBlock value.
	  {
		  answer.
		  answer class } ]
		  on: Error
		  do: [ :error | error return: { #error. error class } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> answersOf: aMethod [
	"What the reading of the sources answers for aMethod: its source, its time stamp, its preamble, and the source and stamp of its Epicea (Ring) definition"

	| answers |
	answers := OrderedCollection new.
	answers
		add: (self answer: [ aMethod sourceCode ]);
		add: (self answer: [ aMethod timeStamp ]);
		add: (self answer: [ SourceFiles sourcedDataAt: aMethod sourcePointer ]).
	(aMethod respondsTo: #asEpiceaRingDefinition) ifTrue: [
		answers
			add: (self answer: [ aMethod asEpiceaRingDefinition sourceCode ]);
			add: (self answer: [ aMethod asEpiceaRingDefinition stamp ]) ].
	^ answers asArray
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> answersOf: aManager at: aPosition [
	"What aManager answers at aPosition of its .changes file: the chunk, the preamble, the time stamp, and the first characters of the stream"

	| pointer |
	pointer := aManager sourcePointerFromFileIndex: 2 andPosition: aPosition.
	^ {
		  (self answer: [ aManager sourceCodeAt: pointer ]).
		  (self answer: [ aManager sourcedDataAt: pointer ]).
		  (self answer: [ aManager timeStampAt: pointer ]).
		  (self answer: [
			   aManager
				   readStreamAt: pointer
				   ifPresent: [ :stream | stream next: 40 ]
				   ifAbsent: [ #absent ] ]) }
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> assertSameAnswersOf: someMethods [
	"The answers of the overrides for someMethods are Pharo's: all of them read one way then all the other way, and each read both ways in turn"

	| overrides pharo |
	overrides := someMethods collect: [ :each | self answersOf: each ].
	pharo := self pharo: [ someMethods collect: [ :each | self answersOf: each ] ].
	self assert: overrides equals: pharo.
	someMethods doWithIndex: [ :each :index |
		| first second |
		index odd
			ifTrue: [
				first := self answersOf: each.
				second := self pharo: [ self answersOf: each ] ]
			ifFalse: [
				second := self pharo: [ self answersOf: each ].
				first := self answersOf: each ].
		self assert: first equals: second ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> bytesOf: pieces [
	"The bytes of pieces, Strings encoded as UTF-8"

	^ ByteArray streamContents: [ :stream | pieces do: [ :each | stream nextPutAll: each utf8Encoded ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> chunk: aString [
	"aString as a chunk: each $! doubled, then a $!"

	^ (aString copyReplaceAll: '!' with: '!!') , '!'
]

{ #category : 'running' }
VMPrimitiveOverridesSourcesTest >> defaultTimeLimit [
	"Pharo's getPreambleAt: refills a buffer for every byte it moves back: thousands of them, in the WebAssembly VM too"

	^ 600 seconds
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> directory [
	"A new directory next to the image, removed by tearDown"

	^ directory ifNil: [
		  directory := (FileLocator imageDirectory resolve / ('vmpo-sources-' , Time microsecondClockValue printString))
			               ensureCreateDirectory;
			               yourself ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> managerWithChanges: aString [
	"A sources manager of its own, like SourceFiles, on new files: a .sources file that is read only, and a .changes file that starts with aString; and a second manager on the same two files, which has its own read-only copies"

	| sources changes first second |
	(self directory / 'test.sources') binaryWriteStreamDo: [ :stream |
		stream nextPutAll: (self bytesOf: { (self chunk: 'sources header') }) ].
	(self directory / 'test.changes') binaryWriteStreamDo: [ :stream | stream nextPutAll: (self bytesOf: { aString }) ].
	sources := self sourceFileNamed: 'test.sources' readOnly: true.
	changes := self sourceFileNamed: 'test.changes' readOnly: false.
	self assert: changes isReadOnly not.
	first := SourceFiles class new.
	second := SourceFiles class new.
	{ first. second } do: [ :each |
		each
			sourcesFileStream: sources;
			changesFileStream: changes.
		managers add: each ].
	^ { first. second }
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> newClassFactory [
	"Pharo 13 and later make test classes in an environment of their own, Pharo 12 in the image's"

	^ (Smalltalk globals at: #SystemEnvironment ifAbsent: [ nil ])
		  ifNil: [ ClassFactoryForTestCase new ]
		  ifNotNil: [ :environment | ClassFactoryForTestCase environment: environment new ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> pharo: aBlock [

	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: false ]
]

{ #category : 'data' }
VMPrimitiveOverridesSourcesTest >> pieces [
	"What the generated files are made of: text, $!s, separators, characters of 2, 3 and 4 bytes, a preamble, and 520 bytes without a $!, more than the 512 bytes that getPreambleAt: looks at first"

	^ {
		  'abc'.
		  'x'.
		  '!'.
		  '!!'.
		  ' '.
		  String cr.
		  String lf.
		  'é'.
		  (String with: (Character value: 16r20AC)).
		  (String with: (Character value: 16r1F600)).
		  'Object methodsFor: ''tests'' stamp: ''ab 11/28/2026 12:00'''.
		  (String new: 520 withAll: $y) }
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> preambleAnswersOf: aSourceFile at: aPosition [
	"What getPreambleAt: answers at aPosition, and the position of the binary stream after it"

	^ {
		  (self answer: [ aSourceFile getPreambleAt: aPosition ]).
		  ((aSourceFile instVarNamed: #stream) wrappedStream position) }
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> preambleOf: aStamp [
	"A preamble, as the .changes file has them before the source of a method"

	^ '!VMPOTest methodsFor: ''tests'' stamp: ''' , aStamp , '''!' , String cr
]

{ #category : 'running' }
VMPrimitiveOverridesSourcesTest >> setUp [

	super setUp.
	openFiles := OrderedCollection new.
	managers := OrderedCollection new
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> sourceFileNamed: aString readOnly: aBoolean [
	"A SourceFile on the file aString of my directory, opened as SourceFiles opens its files: SourceFile class>>#on:potentialLocations: in Pharo 12 and 13, #lookupFileNamed:potentialLocations: in Pharo 14 and later"

	| file |
	file := (SourceFile class canUnderstand: #lookupFileNamed:potentialLocations:)
		        ifTrue: [ SourceFile perform: #lookupFileNamed:potentialLocations: with: aString with: { self directory } ]
		        ifFalse: [ SourceFile perform: #on:potentialLocations: with: aString with: { self directory } ].
	file tryOpenReadOnly: aBoolean.
	openFiles add: file.
	^ file
]

{ #category : 'helpers' }
VMPrimitiveOverridesSourcesTest >> sourcesMethods [
	"Methods of the image whose sources are in the .sources file: one in 200, at most 400"

	| methods |
	methods := OrderedCollection new.
	SystemNavigation default allMethods doWithIndex: [ :each :index |
		(index \\ 200 = 0 and: [ methods size < 400 and: [ each sourcePointer notNil and: [ (SourceFiles fileIndexFromSourcePointer: each sourcePointer) = 1 ] ] ])
			ifTrue: [ methods add: each ] ].
	^ methods asArray
]

{ #category : 'running' }
VMPrimitiveOverridesSourcesTest >> tearDown [

	VMPrimitiveOverrides hidden: false.
	classFactory ifNotNil: [ :factory | factory cleanUp ].
	managers do: [ :each | each emptyReadStreamsQueue ].
	openFiles do: [ :each | each close ].
	directory ifNotNil: [ :each | each ensureDeleteAll ].
	super tearDown
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testChunkCompletedAfterARead [
	"A chunk in two parts: the first part is read, which fills the buffer of the read-only copy up to the end of the file; after the second part is appended, the buffer is kept, and the read goes on past its end into the new bytes"

	| pair overrides pharo position text |
	pair := self managerWithChanges: (self chunk: 'changes header').
	overrides := pair first.
	pharo := pair second.
	text := 'first part, ' , (String with: (Character value: 16r20AC)).
	overrides changesFileStream setToEnd; nextPutAll: (self preambleOf: 'ab 11/28/2026 12:00').
	position := overrides changesFileStream position.
	overrides changesFileStream nextPutAll: text; flush.
	self assert: (self answersOf: overrides at: position) equals: (self pharo: [ self answersOf: pharo at: position ]).
	self assert: (overrides sourceCodeAt: (overrides sourcePointerFromFileIndex: 2 andPosition: position)) equals: text.
	overrides changesFileStream setToEnd; nextPutAll: (self chunk: ' and the second, with a ! inside'); flush.
	text := text , ' and the second, with a ! inside'.
	self assert: (overrides sourceCodeAt: (overrides sourcePointerFromFileIndex: 2 andPosition: position)) equals: text.
	self assert: (self answersOf: overrides at: position) equals: (self pharo: [ self answersOf: pharo at: position ]).
	"the same with the flush deferred: the reads flush the writer (ensureWrittenPosition:)"
	overrides changesFileStream setToEnd; nextPutAll: (self preambleOf: 'cd 11/28/2026 12:01').
	position := overrides changesFileStream position.
	overrides changesFileStream nextPutAll: 'unflushed'.
	self assert: (overrides sourceCodeAt: (overrides sourcePointerFromFileIndex: 2 andPosition: position)) equals: 'unflushed'.
	overrides changesFileStream setToEnd; nextPutAll: (self chunk: ' then completed').
	self assert: (overrides sourceCodeAt: (overrides sourcePointerFromFileIndex: 2 andPosition: position)) equals: 'unflushed then completed'.
	self assert: (self answersOf: overrides at: position) equals: (self pharo: [ self answersOf: pharo at: position ])
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testCompiledMethodsWhileReading [
	"Methods compiled into a new class, their sources appended to the .changes file, and after each compilation the sources, time stamps, preambles and Epicea definitions of the methods so far and of methods of the .sources file, read both ways and compared; then the same with the flush of the .changes file deferred"

	| class compiled sourcesMethods sources |
	classFactory := self newClassFactory.
	class := classFactory newClass.
	sourcesMethods := self sourcesMethods first: 20.
	sources := OrderedCollection new.
	sources
		add: 'm1 ^ 1';
		add: 'm2 ^ ''' , (String with: $é with: (Character value: 16r20AC) with: (Character value: 16r1F600)) , '''';
		add: 'm3 ^ ''a!b!!c!''';
		add: 'm4 "a comment, a ! and a !!" ^ 4';
		add: 'm5 ^ ''' , (String new: 70000 withAll: $x) , '''';
		add: 'm6 ^ ''' , (String new: 30000 withAll: (Character value: 16r20AC)) , '''';
		add: 'm1 ^ ''m1 again''';
		add: 'm7 ^ 7'.
	compiled := OrderedCollection new.
	sources do: [ :each |
		| selector |
		selector := (each copyUpTo: $ ) asSymbol.
		class compile: each classified: 'tests'.
		self assert: (class >> selector) sourceCode equals: each.
		self assert: (SourceFiles fileIndexFromSourcePointer: (class >> selector) sourcePointer) equals: 2.
		compiled add: class >> selector.
		self assertSameAnswersOf: compiled , sourcesMethods.
		self assertSameAnswersOf: compiled reversed , sourcesMethods reversed ].
	SourceFiles deferFlushDuring: [
		#( 'm8 ^ 8' 'm9 ^ ''!''' 'm10 ^ 10' ) , { ('m11 ^ ''' , (String new: 80000 withAll: $z) , '''') } , #( 'm12 ^ 12' ) do: [ :each |
			| selector |
			selector := (each copyUpTo: $ ) asSymbol.
			class compile: each classified: 'tests'.
			compiled add: class >> selector.
			self assert: (class >> selector) sourceCode equals: each.
			self assertSameAnswersOf: compiled , sourcesMethods ] ].
	self assertSameAnswersOf: compiled , sourcesMethods
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testEndOfTheFile [
	"Positions at the end of the .changes file and after it: a stream at its end, and no stream"

	| pair size |
	pair := self managerWithChanges: (self chunk: 'changes header') , (self preambleOf: 'ab 11/28/2026 12:00') , (self chunk: 'm ^ 1').
	size := pair first changesFileStream size.
	{ size - 1. size. size + 1. size + 100 } do: [ :each |
		self assert: (self answersOf: pair first at: each) equals: (self pharo: [ self answersOf: pair second at: each ]) ].
	self assert: ((self answersOf: pair first at: size + 1) collect: [ :each | each first ]) equals: { nil. ''. ''. #absent }
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testPositionKeepingBuffer [
	"ZnBufferedReadStream>>#positionKeepingBuffer: moves where #position: moves, with one ftell and one seek, as Pharo's #discardBuffer and #position: (no more): it keeps the buffer when the position lies in it, as #position: tests it, and then sets the stream under it again to its own position; else it discards it and seeks there. ZnEncodedReadStream>>#positionKeepingBuffer: then answers as #position: does: back to the beginning of a code point, nothing peeked, or the same error (at the end of the stream, Pharo 12 to 14's ZnUTF8Encoder>>#ensureAtBeginOfCodePointOnStream: sends bitAnd: to nil)"

	| bytes text |
	bytes := ((1 to: 100) collect: [ :each | each \\ 256 ]) asByteArray.
	#( 0 10 37 ) do: [ :start |
		(start - 2 max: 0) to: start + 16 + 2 do: [ :target |
			| counting buffered ftells seeks inside |
			counting := VMPrimitiveOverridesCountingReadStream on: bytes.
			buffered := (ZnBufferedReadStream on: counting) sizeBuffer: 16; yourself.
			buffered position: start; next.
			ftells := counting ftells.
			seeks := counting seeks.
			inside := target between: start and: start + 16.
			buffered positionKeepingBuffer: target.
			self assert: counting ftells - ftells equals: 1.
			self assert: counting seeks - seeks equals: 1.
			self assert: counting position equals: (inside ifTrue: [ start + 16 ] ifFalse: [ target ]).
			self assert: (buffered instVarNamed: #limit) equals: (inside ifTrue: [ 16 ] ifFalse: [ 0 ]).
			self assert: buffered position equals: target.
			self assert: buffered upToEnd equals: (bytes copyFrom: target + 1 to: bytes size) ] ].
	text := self bytesOf: { 'ab'. 'é'. 'cd'. (String with: (Character value: 16r20AC)). 'e!f'. (String with: (Character value: 16r1F600)). 'gh' }.
	0 to: text size do: [ :target |
		#( 0 3 5 ) do: [ :read |
			| answers |
			answers := #( true false ) collect: [ :keeping |
				           | characters |
				           characters := ZnCharacterReadStream
					                         on: ((ZnBufferedReadStream on: text readStream) sizeBuffer: 8; yourself)
					                         encoding: 'utf8'.
				           characters next: read; peek.
				           self answer: [
					           keeping
						           ifTrue: [ characters positionKeepingBuffer: target ]
						           ifFalse: [
							           characters wrappedStream discardBuffer.
							           characters position: target ].
					           {
						           characters position.
						           characters upToEnd.
						           characters position } ] ].
			self assert: answers first equals: answers last ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testOverridesArePresent [
	"The override of the image's version: SourceFileArray's in Pharo 12 and 13, FilesSourcesManager's in Pharo 14 and later; in Pharo 12 and 13, ChunkReadStream>>#next is Pharo's; and no package VM-Plugins-Primitives-Overrides-Pharo13 (that of an earlier version, which held an override of #next for Pharo 14 and later and was loaded in Pharo 13 too)"

	self
		assert: (SourceFiles class >> #readStreamAtFileIndex:atPosition:ifPresent:ifAbsent:) package name
		equals: (SystemVersion current major <= 13
				 ifTrue: [ 'VM-Plugins-Primitives-Overrides-Pharo12' ]
				 ifFalse: [ 'VM-Plugins-Primitives-Overrides-Pharo14' ]).
	self assert: (SourceFile >> #getPreambleAt:) package name equals: 'VM-Plugins-Primitives-Overrides'.
	SystemVersion current major <= 13 ifTrue: [
		self assert: (ChunkReadStream >> #next) package name equals: 'System-Sources'.
		self assert: (ChunkReadStream >> #next) sourceCode equals: VMPrimitiveOverrides pharo12ChunkNextSource ].
	self deny: (PackageOrganizer default hasPackage: 'VM-Plugins-Primitives-Overrides-Pharo13').
	self deny: (MCWorkingCopy hasPackageNamed: 'VM-Plugins-Primitives-Overrides-Pharo13')
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testPharo13PackageForgotten [
	"VMPrimitiveOverrides class>>#forgetPharo13Package, after a load over an earlier version: the package VM-Plugins-Primitives-Overrides-Pharo13 is kept while it holds a method, then removed with its working copy; in Pharo 12 and 13, ChunkReadStream>>#next, when that package holds it, is compiled again from Pharo's source in Pharo's protocol (here the method put there is Pharo's own, so that the chunks are read as before while the test runs)"

	| name |
	name := 'VM-Plugins-Primitives-Overrides-Pharo13'.
	self deny: (PackageOrganizer default hasPackage: name).
	[
	"(without the package, Pharo would give its extension methods to VM-Plugins-Primitives-Overrides, the longest name it begins with)"
	PackageOrganizer default ensurePackage: name.
	self class compile: 'vmpoStaleMarker ^ 13' classified: '*' , name.
	SystemVersion current major <= 13 ifTrue: [
		ChunkReadStream compile: VMPrimitiveOverrides pharo12ChunkNextSource classified: '*' , name.
		self assert: (ChunkReadStream >> #next) package name equals: name ].
	self assert: (PackageOrganizer default hasPackage: name).
	VMPrimitiveOverrides forgetPharo13Package.
	self assert: (PackageOrganizer default hasPackage: name).
	self assert: (self class >> #vmpoStaleMarker) package name equals: name.
	SystemVersion current major <= 13 ifTrue: [
		self assert: (ChunkReadStream >> #next) package name equals: 'System-Sources'.
		self assert: (ChunkReadStream >> #next) protocolName asString equals: 'decorated'.
		self assert: (ChunkReadStream >> #next) sourceCode equals: VMPrimitiveOverrides pharo12ChunkNextSource ].
	self class removeSelector: #vmpoStaleMarker.
	VMPrimitiveOverrides forgetPharo13Package.
	self deny: (PackageOrganizer default hasPackage: name).
	self deny: (MCWorkingCopy hasPackageNamed: name) ] ensure: [
		(self class includesSelector: #vmpoStaleMarker) ifTrue: [ self class removeSelector: #vmpoStaleMarker ].
		(SystemVersion current major <= 13 and: [
			 (ChunkReadStream includesSelector: #next) not or: [ (ChunkReadStream >> #next) protocolName asString ~= 'decorated' ] ]) ifTrue: [
			ChunkReadStream compile: VMPrimitiveOverrides pharo12ChunkNextSource classified: #decorated ].
		VMPrimitiveOverrides forgetPharo13Package ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testPreamblesWithoutABang [
	"Before a position with no $! before it, getPreambleAt: reads from the buffer too (SourceFile>>#preambleFromBufferAt: answers), what Pharo's loop reads then, and leaves the binary stream where it does"

	| bytes file pharo |
	bytes := self bytesOf: { 'abc é'. String cr. (String new: 1200 withAll: $y). (String with: (Character value: 16r20AC)) }.
	(self directory / 'nobang.txt') binaryWriteStreamDo: [ :stream | stream nextPutAll: bytes ].
	file := self sourceFileNamed: 'nobang.txt' readOnly: true.
	pharo := self sourceFileNamed: 'nobang.txt' readOnly: true.
	0 to: bytes size - 1 do: [ :position |
		| answer |
		answer := self answer: [ file preambleFromBufferAt: position ].
		self deny: answer first isNil.
		self assert: { answer. (file instVarNamed: #stream) wrappedStream position } equals: (self pharo: [ self preambleAnswersOf: pharo at: position ]) ].
	self assert: (file preambleFromBufferAt: bytes size) isNil
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testPreamblesOfGeneratedFiles [
	"getPreambleAt: at every position of generated files (before the first byte and past the last too), through buffers of several sizes, backwards and shuffled, compared with Pharo's code: the answer, its class, or the error, and the position of the binary stream after it"

	| random |
	random := Random seed: 20261128.
	1 to: 4 do: [ :round |
		| bytes name positions |
		bytes := self bytesOf: ((1 to: (random nextInteger: 25)) collect: [ :i | self pieces atRandom: random ]).
		"a file that holds no $!, and one that starts with one"
		round = 1 ifTrue: [ bytes := self bytesOf: { 'abc é'. String cr. (String new: 530 withAll: $y) } ].
		round = 2 ifTrue: [ bytes := self bytesOf: { '!abc'. (String new: 530 withAll: $y). '!' } ].
		name := 'preambles' , round printString , '.txt'.
		(self directory / name) binaryWriteStreamDo: [ :stream | stream nextPutAll: bytes ].
		positions := (-2 to: bytes size + 2) asArray.
		{ positions reversed. (positions copy shuffleBy: random) } doWithIndex: [ :order :orderIndex |
			#( 16 512 65536 ) do: [ :bufferSize |
				| overrides pharo |
				overrides := self sourceFileNamed: name readOnly: true.
				pharo := self sourceFileNamed: name readOnly: true.
				{ overrides. pharo } do: [ :each |
					(each instVarNamed: #stream) wrappedStream
						sizeBuffer: bufferSize;
						discardBuffer ].
				order doWithIndex: [ :position :index |
					| first second |
					(index + orderIndex) odd
						ifTrue: [
							first := self preambleAnswersOf: overrides at: position.
							second := self pharo: [ self preambleAnswersOf: pharo at: position ] ]
						ifFalse: [
							second := self pharo: [ self preambleAnswersOf: pharo at: position ].
							first := self preambleAnswersOf: overrides at: position ].
					self assert: first equals: second ].
				overrides close.
				pharo close ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testRandomAppendsAndReads [
	"Random steps on the .changes file of a manager of my own: whole chunks after a preamble, chunks in two parts, long chunks (past the 64 KB buffer), flushed or not, and between them reads at the positions written so far, compared with a second manager on the same files that runs Pharo's code"

	| random pair positions pending |
	random := Random seed: 42.
	pair := self managerWithChanges: (self chunk: 'changes header').
	positions := OrderedCollection new.
	pending := nil.
	1 to: 120 do: [ :step |
		| writer choice |
		writer := pair first changesFileStream.
		choice := random nextInteger: 10.
		choice <= 3 ifTrue: [
			| text |
			text := String streamContents: [ :stream |
				        stream nextPutAll: 'm' , step printString.
				        (random nextInteger: 6) timesRepeat: [ stream nextPutAll: (self pieces atRandom: random) ].
				        (random nextInteger: 8) = 1 ifTrue: [ stream nextPutAll: (String new: 70000 + (random nextInteger: 1000) withAll: $w) ] ].
			pending ifNotNil: [
				writer setToEnd; nextPutAll: (self chunk: ' completed').
				pending := nil ].
			writer setToEnd; nextPutAll: (self preambleOf: 'ab 11/28/2026 12:' , (step \\ 60) printString).
			positions add: writer position.
			writer nextPutAll: (self chunk: text) ].
		(choice = 4 and: [ pending isNil ]) ifTrue: [
			writer setToEnd; nextPutAll: (self preambleOf: 'cd 11/28/2026 13:00').
			pending := writer position.
			positions add: pending.
			writer nextPutAll: 'part ' , step printString , (String with: (Character value: 16r20AC)) ].
		(choice = 5 and: [ pending notNil ]) ifTrue: [
			writer setToEnd; nextPutAll: (self chunk: ' completed').
			pending := nil ].
		(random nextInteger: 2) = 1 ifTrue: [ writer flush ].
		choice >= 6 ifTrue: [
			(positions isEmpty ifTrue: [ #(  ) ] ifFalse: [ (1 to: (random nextInteger: 4)) collect: [ :i | positions atRandom: random ] ]) do: [ :position |
				(random nextInteger: 2) = 1
					ifTrue: [
						self assert: (self answersOf: pair first at: position) equals: (self pharo: [ self answersOf: pair second at: position ]) ]
					ifFalse: [
						| second |
						second := self pharo: [ self answersOf: pair second at: position ].
						self assert: (self answersOf: pair first at: position) equals: second ] ] ] ].
	positions do: [ :position |
		self assert: (self answersOf: pair first at: position) equals: (self pharo: [ self answersOf: pair second at: position ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesSourcesTest >> testSourcesOfTheImage [
	"Methods of the image, in the .sources and the .changes files, read in the order of their positions, in the reverse order and shuffled"

	| methods |
	methods := OrderedCollection new.
	SystemNavigation default allMethods doWithIndex: [ :each :index |
		(index \\ 199 = 0 and: [ each sourcePointer notNil ]) ifTrue: [ methods add: each ] ].
	methods := methods asArray sort: [ :a :b | a sourcePointer <= b sourcePointer ].
	self assert: methods size > 300.
	self assertSameAnswersOf: methods.
	self assertSameAnswersOf: methods reversed.
	self assertSameAnswersOf: (methods copy shuffleBy: (Random seed: 7))
]
