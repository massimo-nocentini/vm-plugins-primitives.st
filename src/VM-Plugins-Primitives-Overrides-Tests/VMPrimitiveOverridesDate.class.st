"
I am a subclass of Date of a user, which changes nothing: the overrides of `Date` take their fast paths only for Dates, not for me, and `VMPrimitiveOverridesDateTest` checks that I get Pharo's answers.
"
Class {
	#name : 'VMPrimitiveOverridesDate',
	#superclass : 'Date',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}
