"
I am a subclass of Duration of a user that changes `ticks`, as a library of whole seconds might: my ticks drop the nanoseconds. `DateAndTime>>#+` takes its fast path only for Durations, not for me, and sends me `ticks` as Pharo's code does; `VMPrimitiveOverridesDateTest` adds me to DateAndTimes and subtracts me from Dates and DateAndTimes.
"
Class {
	#name : 'VMPrimitiveOverridesDuration',
	#superclass : 'Duration',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'private' }
VMPrimitiveOverridesDuration >> ticks [

	^ super ticks
		  at: 3 put: 0;
		  yourself
]
