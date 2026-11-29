"
I hold the switch of the override of `RunArray>>#copyReplaceFrom:to:with:` (behind the appends, replacements, concatenations and attributes of Texts). The override is in the package `VM-Plugins-Primitives-Overrides-Text`; the methods it sends (`RunArray>>#copyReplaceRunsFrom:to:with:` and the methods that one sends) are in my package, `VM-Plugins-Primitives-Overrides-Text-Support`, loaded before it.

Neither package is in an older version of `BaselineOfVMPluginsPrimitives`, and none of their methods is in an older package: loading an older version over this one leaves them as they are, and `RunArray` keeps a `copyReplaceFrom:to:with:` (Monticello does not put back the method an extension replaced: without one, RunArray would inherit `SequenceableCollection>>#copyReplaceFrom:to:with:`, which answers other runs, and Text appends would take a time cubic in their runs).

- The switch is the value of the global variable `VMPrimitiveTextOverridesRuns`, which the override reads without a message and compares with `runs size`: `SmallInteger maxVal` (`runsHidden`) while `VMPrimitiveOverrides hidden: true` (which sets it through my `hidden:`) and after I am removed from the system (my `unload`), when Pharo's code runs; else the number of runs of a receiver from which the override makes the copy itself (`runsMinimumOfThisVM`: 0 on Cog; 100 on the interpreter, the WebAssembly VM among them, where Pharo's code is the faster one for fewer runs). It is set again when the image starts (`startUp:`), since the image may start on another VM. It is never nil, which the override does not test (`BaselineOfVMPluginsPrimitives>>#textOverridesPreLoad` sets it before the override is loaded, also over a version that left it nil). While Metacello loads my package over a version of it, it is `SmallInteger maxVal` (`BaselineOfVMPluginsPrimitives>>#textSupportPreLoad`, then `#textSupportPostLoad`), so that the override does not send a method of my package that is not installed yet.
- `runsMinimum` answers it, for the tests; `runsMinimum:during:` sets it while a block runs.
"
Class {
	#name : 'VMPrimitiveTextOverrides',
	#superclass : 'Object',
	#category : 'VM-Plugins-Primitives-Overrides-Text-Support',
	#package : 'VM-Plugins-Primitives-Overrides-Text-Support'
}

{ #category : 'switch' }
VMPrimitiveTextOverrides class >> hidden: aBoolean [
	"true: the override of RunArray>>#copyReplaceFrom:to:with: runs Pharo's code; false: it makes the copy from runsMinimumOfThisVM runs. Sent by VMPrimitiveOverrides class>>#hidden:"

	Smalltalk globals at: #VMPrimitiveTextOverridesRuns put: (aBoolean == true
			 ifTrue: [ self runsHidden ]
			 ifFalse: [ self runsMinimumOfThisVM ])
]

{ #category : 'class initialization' }
VMPrimitiveTextOverrides class >> initialize [

	SessionManager default registerUserClassNamed: self name.
	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'switch' }
VMPrimitiveTextOverrides class >> runsMinimum [
	"The switch, the value of the global variable VMPrimitiveTextOverridesRuns, which the override reads: the number of runs from which the override makes the copy (runsHidden: never, Pharo's code)"

	^ Smalltalk globals at: #VMPrimitiveTextOverridesRuns ifAbsent: [ nil ]
]

{ #category : 'switch' }
VMPrimitiveTextOverrides class >> runsHidden [
	"The switch while VMPrimitiveOverrides is hidden and after I am removed: more runs than any receiver has, so that Pharo's code runs"

	^ SmallInteger maxVal
]

{ #category : 'switch' }
VMPrimitiveTextOverrides class >> runsMinimum: anInteger during: aBlock [
	"The value of aBlock, run with the switch at anInteger (a SmallInteger), then set back"

	| saved |
	saved := self runsMinimum.
	Smalltalk globals at: #VMPrimitiveTextOverridesRuns put: anInteger.
	^ aBlock ensure: [ Smalltalk globals at: #VMPrimitiveTextOverridesRuns put: saved ]
]

{ #category : 'switch' }
VMPrimitiveTextOverrides class >> runsMinimumOfThisVM [
	"The number of runs of a receiver from which the override makes the copy itself. On Cog, every number: the override is faster from 1 run (Pharo 15, in one image, Pharo's method and the override swapped: 1.2 to 1.5 times for attributes of 3 characters in Texts of 4 to 200 runs, 1.5 to 2.1 times for appends of 3 to 150 pieces). On the interpreter (the WebAssembly VM), 100: there, inside these workloads, each line of the override's straight code costs about 0.1 microseconds, where its loops and Pharo's small methods, run again and again, cost little, so that in Texts of 4 to 66 runs the attributes of 3 characters took 4 to 24% more time with the override; for 100 runs it is 1.03 times faster, for 200 runs 1.13 times, and appends gain from 50 pieces on (1.09 to 1.35 times for 50 to 150). Below the minimum the override costs its one comparison of runs size with the switch: 0.97 to 1.01 times Pharo's time on Texts of 0 to 66 runs in node (Pharo's method against a second copy of itself: 0.99 to 1.01)"

	^ Smalltalk vm isRunningCogit
		  ifTrue: [ 0 ]
		  ifFalse: [ 100 ]
]

{ #category : 'system startup' }
VMPrimitiveTextOverrides class >> startUp: resuming [
	"The image may start on another VM: runsMinimumOfThisVM again"

	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'class initialization' }
VMPrimitiveTextOverrides class >> unload [
	"Sent when I am removed from the system, before the extension methods of my package are removed: the switch becomes runsHidden, so that the override runs Pharo's code and sends none of the methods of my package, which are removed, then loaded again with me, before my initialize sets the switch"

	SessionManager default unregisterClassNamed: self name.
	Smalltalk globals at: #VMPrimitiveTextOverridesRuns put: self runsHidden
]
