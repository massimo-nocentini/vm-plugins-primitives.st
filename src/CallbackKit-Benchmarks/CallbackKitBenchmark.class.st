"
I measure the callback kit on the VM that runs me (pharo-vm `docs/CallbackKit.md`), as gate G-C of the Phase 2 specification (section 4.8) asks, and print a table: `CallbackKitBenchmark run`, or `CallbackKitBenchmark new calls: 100000; report`.

- M1, the kit call: `calls` (1,000,000 by default) callbacks of `[ :i | i ]` in one operation of the `CallbackKitTestPlugin` (`CallbackKitTestPrimitives class>>#callN:do:`, through `CallbackKitOperation>>#run:`): nanoseconds per callback, against T1, at most 350 ns;
- the cost of one operation: `calls // 10` operations of one callback each (an operation, its registry and `run:`): nanoseconds per operation.

Each measure is the best of `repeats` (5) runs, after a warm-up run, each run after `Smalltalk garbageCollectMost`. `results` keeps the rows ({name. value. unit}). The plugin's other users measure themselves the same way: sqlite.st's `SQLiteCallbackBenchmark` (M2 to M4). Without a backend (WebAssembly, or no plugin) the report says so and measures nothing. I am not run by any test; `bestOf:` is what the other benchmarks of the kit may reuse.
"
Class {
	#name : 'CallbackKitBenchmark',
	#superclass : 'Object',
	#instVars : [
		'calls',
		'repeats',
		'results'
	],
	#category : 'CallbackKit-Benchmarks',
	#package : 'CallbackKit-Benchmarks'
}

{ #category : 'measuring' }
CallbackKitBenchmark class >> bestOf: repeats microsecondsToRun: aBlock [
	"The least microseconds of repeats runs of aBlock, after a warm-up run, each run after garbageCollectMost"

	aBlock value.
	^ ((1 to: repeats) collect: [ :k |
		   | start |
		   Smalltalk garbageCollectMost.
		   start := Time microsecondClockValue.
		   aBlock value.
		   Time microsecondClockValue - start ]) min
]

{ #category : 'running' }
CallbackKitBenchmark class >> run [
	"Run me with my default sizes and answer the report (a String)"

	^ self new report
]

{ #category : 'private' }
CallbackKitBenchmark >> add: aName value: aNumber unit: aString [

	results add: {
			aName.
			aNumber.
			aString }
]

{ #category : 'running' }
CallbackKitBenchmark >> benchKitCall [
	"M1: calls callbacks of [ :i | i ] in one operation; answer the sum (1 + 2 + ... + calls)"

	| prims sum microseconds |
	prims := self primitives.
	microseconds := self class bestOf: repeats microsecondsToRun: [ sum := prims callN: calls do: [ :i | i ] ].
	self add: 'M1 kit call, ' , calls printString , ' callbacks in one operation (ns per callback; T1 <= 350)' value: microseconds * 1000 / calls unit: 'ns'.
	^ sum
]

{ #category : 'running' }
CallbackKitBenchmark >> benchOperation [
	"calls // 10 operations of one callback each; answer the number of operations"

	| prims count microseconds |
	prims := self primitives.
	count := calls // 10.
	microseconds := self class bestOf: repeats microsecondsToRun: [ 1 to: count do: [ :k | prims callN: 1 do: [ :i | i ] ] ].
	self add: 'one operation of one callback, ' , count printString , ' operations (ns per operation)' value: microseconds * 1000 / count unit: 'ns'.
	^ count
]

{ #category : 'accessing' }
CallbackKitBenchmark >> calls: anInteger [

	calls := anInteger
]

{ #category : 'initialization' }
CallbackKitBenchmark >> initialize [

	super initialize.
	calls := 1000000.
	repeats := 5.
	results := OrderedCollection new
]

{ #category : 'testing' }
CallbackKitBenchmark >> isAvailable [

	^ CallbackKit isAvailableFor: self primitives
]

{ #category : 'measuring' }
CallbackKitBenchmark >> kitCallNanoseconds [
	"M1 alone: nanoseconds per callback"

	results := OrderedCollection new.
	self benchKitCall.
	^ results first second
]

{ #category : 'accessing' }
CallbackKitBenchmark >> primitives [

	^ CallbackKitTestPrimitives
]

{ #category : 'running' }
CallbackKitBenchmark >> report [
	"Measure and answer the table as a String"

	results := OrderedCollection new.
	^ String streamContents: [ :stream |
		  stream
			  nextPutAll: 'CallbackKitBenchmark on ';
			  nextPutAll: Smalltalk vm version lines first;
			  nextPutAll: ', ';
			  nextPutAll: SystemVersion current printString;
			  cr.
		  self isAvailable
			  ifFalse: [
				  stream
					  nextPutAll: 'no backend of the callback kit for the CallbackKitTestPlugin here: nothing measured';
					  cr ]
			  ifTrue: [
				  stream
					  nextPutAll: 'backend ';
					  print: (CallbackKit backendFor: self primitives);
					  cr.
				  self benchKitCall.
				  self benchOperation.
				  results do: [ :each |
					  stream
						  nextPutAll: each first;
						  nextPutAll: ': ';
						  nextPutAll: (each second asFloat printShowingDecimalPlaces: 1);
						  space;
						  nextPutAll: each third;
						  cr ] ] ]
]

{ #category : 'accessing' }
CallbackKitBenchmark >> repeats: anInteger [

	repeats := anInteger
]

{ #category : 'accessing' }
CallbackKitBenchmark >> results [

	^ results
]
