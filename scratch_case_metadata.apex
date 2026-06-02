Schema.DescribeFieldResult fieldResult = Case.Type.getDescribe();
List<Schema.PicklistEntry> ple = fieldResult.getPicklistValues();
System.debug('--- CASE TYPE VALUES ---');
for(Schema.PicklistEntry f : ple) {
    System.debug('TYPE_VALUE: ' + f.getValue() + ' (' + f.getLabel() + ')');
}

Schema.DescribeFieldResult pResult = Case.Priority.getDescribe();
List<Schema.PicklistEntry> pPle = pResult.getPicklistValues();
System.debug('--- CASE PRIORITY VALUES ---');
for(Schema.PicklistEntry f : pPle) {
    System.debug('PRIORITY_VALUE: ' + f.getValue() + ' (' + f.getLabel() + ')');
}
