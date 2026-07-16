@isTest
private class QuotePDFVersionHandlerTest {

    static Quote makeQuote(String status, String version, Boolean createdInitial){

        Quote q = new Quote();
        q.Id = Id.valueOf('0Q0' + String.valueOf(Math.abs(Crypto.getRandomInteger())).leftPad(12,'0'));
        q.Status = status;
        q.Created_In_Initial__c = createdInitial;
        q.Quote_Number_Constant__c = 'EAC001000';
        q.Quote_PDF_Version__c = version;
        return q;
    }

    @isTest static void firstVersion(){
        Quote oldQ = makeQuote('Approved', null, false);
        Quote newQ = makeQuote('Draft', null, false);

        QuotePDFVersionHandler.handlePDFVersioning(
            new List<Quote>{newQ},
            new Map<Id,Quote>{newQ.Id=>oldQ}
        );

        System.assertEquals('EAC001000', newQ.Quote_PDF_Version__c);
    }

    @isTest static void incrementVersion(){
        Quote oldQ = makeQuote('Approved', 'EAC001000V2', false);
        Quote newQ = makeQuote('Draft', 'EAC001000V2', false);

        QuotePDFVersionHandler.handlePDFVersioning(
            new List<Quote>{newQ},
            new Map<Id,Quote>{newQ.Id=>oldQ}
        );

        System.assertEquals('EAC001000V3', newQ.Quote_PDF_Version__c);
    }

    @isTest static void versionWithoutV(){
        Quote oldQ = makeQuote('Approved', 'EAC001000', false);
        Quote newQ = makeQuote('Draft', 'EAC001000', false);

        QuotePDFVersionHandler.handlePDFVersioning(
            new List<Quote>{newQ},
            new Map<Id,Quote>{newQ.Id=>oldQ}
        );

        System.assertEquals('EAC001000V2', newQ.Quote_PDF_Version__c);
    }

    @isTest static void badFormat(){
        Quote oldQ = makeQuote('Approved', 'EAC001000VXYZ', false);
        Quote newQ = makeQuote('Draft', 'EAC001000VXYZ', false);

        QuotePDFVersionHandler.handlePDFVersioning(
            new List<Quote>{newQ},
            new Map<Id,Quote>{newQ.Id=>oldQ}
        );

        System.assertEquals('EAC001000V2', newQ.Quote_PDF_Version__c);
    }

    @isTest static void skipInitial(){
        Quote oldQ = makeQuote('Approved', null, true);
        Quote newQ = makeQuote('Draft', null, true);

        QuotePDFVersionHandler.handlePDFVersioning(
            new List<Quote>{newQ},
            new Map<Id,Quote>{newQ.Id=>oldQ}
        );

        System.assertNotEquals(null, newQ.Quote_PDF_Version__c);
    }

    @isTest static void statusNotDraft(){
        Quote oldQ = makeQuote('Approved', null, false);
        Quote newQ = makeQuote('Approved', null, false);

        QuotePDFVersionHandler.handlePDFVersioning(
            new List<Quote>{newQ},
            new Map<Id,Quote>{newQ.Id=>oldQ}
        );

        System.assertEquals(null, newQ.Quote_PDF_Version__c);
    }
}