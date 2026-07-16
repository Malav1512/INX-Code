public class FieldMetadataExporter {

    public static void sendFieldDetails(String objectName, String emailAddress) {

        Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectName);

        if (objType == null) {
            throw new AuraHandledException('Invalid object name');
        }

        Map<String, Schema.SObjectField> fieldMap =
            objType.getDescribe().fields.getMap();

        // CSV Header
        String csv = 'Field API Name,Label,Data Type,Is Required,Is Custom\n';

        // Build CSV rows
        for (String fieldName : fieldMap.keySet()) {
            Schema.DescribeFieldResult f = fieldMap.get(fieldName).getDescribe();

            csv += fieldName + ',' +
                   f.getLabel().replace(',', ' ') + ',' +
                   f.getType() + ',' +
                   (!f.isNillable()) + ',' +
                   f.isCustom() + '\n';
        }

        // Create email
        Messaging.EmailFileAttachment attachment = new Messaging.EmailFileAttachment();
        attachment.setFileName(objectName + '_Fields.csv');
        attachment.setBody(Blob.valueOf(csv));
        attachment.setContentType('text/csv');

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new String[] { emailAddress });
        mail.setSubject(objectName + ' Field Details');
        mail.setPlainTextBody('Please find attached CSV for field metadata.');
        mail.setFileAttachments(new Messaging.EmailFileAttachment[] { attachment });

        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
    }
}