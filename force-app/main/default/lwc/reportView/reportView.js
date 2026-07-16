import { LightningElement, api, track, wire } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import chartjs from '@salesforce/resourceUrl/chartjs';
import getCaseReportData from '@salesforce/apex/ReportsController.getCaseReportData';
import getDeviceReportData from '@salesforce/apex/ReportsController.getDeviceReportData';
import getLicenseReportData from '@salesforce/apex/ReportsController.getLicenseReportData';

export default class ReportView extends NavigationMixin(LightningElement) {
    @track reportName = 'My Cases';
    @track reportType = 'Cases';
    @track columns = [];
    @track rawCases = []; // Holds current formatted row items
    
    @track showRowCounts = true;
    @track showDetailRows = true;
    @track showSubtotals = true;
    @track showGrandTotal = true;
    @track showChart = true;
    @track showFilters = false;
    @track collapsedGroups = {};
    @track sortField = '';
    @track sortDirection = 'asc';
    @track showTicketReport = false;
    @track caseFilter;
    @track licenseFilter;
    @track deviceFilter;

    _documentClickListenerAdded = false;
    _documentClickHandler = event => {
        const popover = this.template.querySelector('.filter-popover');
        const buttonWrapper = this.template.querySelector('.filter-button-wrapper');
        if (!popover || !buttonWrapper) {
            return;
        }

        const path = event.composedPath ? event.composedPath() : null;
        const clickedInside = path
            ? path.includes(popover) || path.includes(buttonWrapper)
            : (event.target && (event.target.closest('.filter-popover') || event.target.closest('.filter-button-wrapper')));

        if (clickedInside) {
            return;
        }

        this.showFilters = false;
        this._removeDocumentClickListener();
    };

    // Filter state
    @track statusOptions = ['All Status', 'New', 'Working', 'Escalated', 'Closed', 'Resolved', 'In Progress', 'Open'];
    @track statusValue;
    @track priorityValue;
    @track searchValue = '';
    @track error;

    get priorityOptions() {
        if (this.reportType === 'Licenses') {
            return ['All Priority', 'Critical', 'Medium', 'Standard'];
        }
        return ['All Priority', 'High', 'Medium', 'Low'];
    }

    get showPriorityFilter() {
        return this.caseFilter || this.licenseFilter || this.showTicketReport;
    }

    get showStatusFilter() {
        return this.caseFilter || this.showTicketReport;
    }

    get caseStatusFilter() {
        return this.statusValue && this.statusValue !== 'All Status' ? this.statusValue : null;
    }

    get casePriorityFilter() {
        return this.priorityValue && this.priorityValue !== 'All Priority' ? this.priorityValue : null;
    }

    get caseSearchFilter() {
        return this.searchValue && this.searchValue.trim() !== '' ? this.searchValue.trim() : null;
    }

    reportId;
    groupByField = 'status';
    chartjsLoaded = false;
    chartInstance;

    caseData;
    deviceData;
    licenseData;

    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        if (pageRef && pageRef.state) {
            this.reportId = pageRef.state.c__reportId || 'mock-2';
            const stateName = pageRef.state.c__reportName;
            
            if (this.reportId === 'mock-3' || (stateName && (stateName.toLowerCase().includes('renewal') || stateName.toLowerCase().includes('license') || stateName.toLowerCase().includes('licence')))) {
                this.reportType = 'Licenses';
                this.reportName = stateName || 'Device License Renewal Forecast';
                this.licenseFilter = true;
            } else if (this.reportId === 'mock-5' || (stateName && (stateName.toLowerCase().includes('device') || stateName.toLowerCase().includes('shipment')))) {
                this.reportType = 'Devices';
                this.reportName = stateName || 'Partner Device Inventory and Shipments';
                this.deviceFilter = true;
            } else if (this.reportId === 'mock-4' || (stateName && stateName.toLowerCase().includes('tickets'))) {
                this.reportType = 'Tickets by Customer';
                this.reportName = stateName || 'Tickets by Customer';
                this.showTicketReport = true;
            } else {
                this.reportType = 'Cases';
                this.reportName = stateName || 'Critical Technical Cases Log';
                this.caseFilter = true;
            }
            if(!this.showTicketReport) {
                this.processReportData();
            }
        }
    }


    @wire(getCaseReportData, { statusFilter: '$caseStatusFilter', priorityFilter: '$casePriorityFilter', searchFilter: '$caseSearchFilter' })
    wiredCases(result) {
        this.caseData = result;
        console.log('Wired cases result:', this.caseSearchFilter, result);
        this.processReportData();
    }

    @wire(getDeviceReportData,{searchFilter: '$caseSearchFilter'})
    wiredDevices(result) {
        this.deviceData = result;
        this.processReportData();
    }

    @wire(getLicenseReportData,{searchFilter: '$caseSearchFilter'})
    wiredLicenses(result) {
        this.licenseData = result;
        this.processReportData();
    }

    toggleChartVisibility() {
        this.showChart = !this.showChart;
    }

    handleBackToReports(event) {
        event.preventDefault();
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Reports_Management__c'
            }
        });
    }

    handleEdit() {
        this.dispatchEvent(new ShowToastEvent({
            title: 'Edit Mode',
            message: 'Report builder mode is not available in portal view.',
            variant: 'info'
        }));
    }

    handleFilterToggle() {
        this.showFilters = !this.showFilters;
        if (this.showFilters) {
            setTimeout(() => this._addDocumentClickListener(), 0);
        } else {
            this._removeDocumentClickListener();
        }
    }

    handlePopoverClick(event) {
        event.stopPropagation();
    }

    _addDocumentClickListener() {
        if (!this._documentClickListenerAdded) {
            document.addEventListener('click', this._documentClickHandler);
            this._documentClickListenerAdded = true;
        }
    }

    _removeDocumentClickListener() {
        if (this._documentClickListenerAdded) {
            document.removeEventListener('click', this._documentClickHandler);
            this._documentClickListenerAdded = false;
        }
    }

    disconnectedCallback() {
        this._removeDocumentClickListener();
    }

    handleStatusChange(event) {
        this.statusValue = event.detail.value;
    }

    handlePriorityChange(event) {
        this.priorityValue = event.detail.value;
        if (this.reportType === 'Licenses') {
            this.processReportData();
        }
    }

    handleSearchChange(event) {
        this.searchValue = event.target.value;
        if(this.reportType === 'Tickets by Customer') {
            const ticketReportCmp = this.template.querySelector('c-customer-ticket-report');
            if (ticketReportCmp) {
                ticketReportCmp.loadReportData(this.searchValue);
            }
        }
    }

    clearFilters() {
        this.statusValue = '';
        this.priorityValue = '';
        this.searchValue = '';
        if (this.reportType === 'Licenses' || this.reportType === 'Devices') {
            this.processReportData();
        }
    }

    handleSearchToggle() {
        this.dispatchEvent(new ShowToastEvent({
            title: 'Search',
            message: 'Report search is not available in portal view.',
            variant: 'info'
        }));
    }

    handleRefresh() {
        if (this.showTicketReport) {
            const ticketReportCmp = this.template.querySelector('c-customer-ticket-report');
            if (ticketReportCmp) {
                ticketReportCmp.refreshReport()
                    .catch(error => {
                        console.error('Error refreshing ticket report:', error);
                    });
            }
            return;
        }

        let refreshPromise;
        if (this.reportType === 'Licenses' && this.licenseData) {
            refreshPromise = refreshApex(this.licenseData);
        } else if (this.reportType === 'Devices' && this.deviceData) {
            refreshPromise = refreshApex(this.deviceData);
        } else if (this.reportType === 'Cases' && this.caseData) {
            refreshPromise = refreshApex(this.caseData);
        }

        if (refreshPromise) {
            this.isLoading = true;
            refreshPromise
                .then(() => {
                    this.processReportData();
                    this.isLoading = false;
                })
                .catch(error => {
                    console.error('Error refreshing data:', error);
                    this.isLoading = false;
                });
        }
    }

    handleExport() {
        try {
            const headers = this.columns.map(c => c.label);
            const csvRows = [];
            csvRows.push(headers.join(','));
            
            const dataToExport = this.groupedReportData || [];
            dataToExport.forEach(group => {
                const rows = group.rows || [];
                rows.forEach(row => {
                    const rowData = row.cells.map(cell => {
                        let val = cell.value !== undefined && cell.value !== null ? String(cell.value) : '';
                        if (cell.isBoolean) {
                            val = cell.booleanValue ? 'True' : 'False';
                        }
                        val = val.replace(/"/g, '""');
                        if (val.includes(',') || val.includes('\n') || val.includes('"')) {
                            val = `"${val}"`;
                        }
                        return val;
                    });
                    csvRows.push(rowData.join(','));
                });
            });
            
            const csvContent = csvRows.join('\n');
            const base64Content = btoa(unescape(encodeURIComponent(csvContent)));
            const dataUri = `data:text/csv;base64,${base64Content}`;
            
            const link = document.createElement('a');
            link.setAttribute('href', dataUri);
            link.setAttribute('download', `${this.reportName}.csv`);
            link.style.visibility = 'hidden';
            
            const container = this.template.querySelector('.report-view-wrapper');
            if (container) {
                container.appendChild(link);
                link.click();
                container.removeChild(link);
            } else {
                link.click();
            }
            
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `Report "${this.reportName}" exported successfully.`,
                variant: 'success'
            }));
        } catch (e) {
            console.error('Error exporting report:', e);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Failed to export report data.',
                variant: 'error'
            }));
        }
    }

    handleExportExcel() {
        try {
            const headers = this.columns.map(c => `<th style="background-color: #0f172a; color: #ffffff; font-weight: bold; border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 11pt; text-align: left;">${c.label}</th>`).join('');
            
            let rowsHtml = '';
            const dataToExport = this.groupedReportData || [];
            
            dataToExport.forEach(group => {
                rowsHtml += `<tr><td colspan="${this.columns.length}" style="font-weight: bold; background-color: #f1f5f9; border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 11pt; text-align: left;">${group.displayName}</td></tr>`;
                const rows = group.rows || [];
                rows.forEach(row => {
                    let rowHtml = '<tr>';
                    row.cells.forEach(cell => {
                        let val = cell.value !== undefined && cell.value !== null ? String(cell.value) : '';
                        if (cell.isBoolean) {
                            val = cell.booleanValue ? 'True' : 'False';
                        }
                        rowHtml += `<td style="border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 10pt; text-align: left;">${val}</td>`;
                    });
                    rowHtml += '</tr>';
                    rowsHtml += rowHtml;
                });
                
                if (group.isSubtotalVisible) {
                    rowsHtml += `<tr><td colspan="${this.columns.length}" style="font-weight: bold; background-color: #f8fafc; border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 10pt; text-align: left;">Subtotal: ${group.count} records</td></tr>`;
                }
            });

            if (this.showGrandTotal) {
                rowsHtml += `<tr><td colspan="${this.columns.length}" style="font-weight: bold; background-color: #e2e8f0; border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 11pt; text-align: left;">Grand Total: ${this.totalRowCount} records</td></tr>`;
            }

            const htmlContent = `
                <html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:x="urn:schemas-microsoft-com:office:excel" xmlns="http://www.w3.org/TR/REC-html40">
                <head>
                    <!--[if gte mso 9]>
                    <xml>
                        <x:ExcelWorkbook>
                            <x:ExcelWorksheets>
                                <x:ExcelWorksheet>
                                    <x:Name>${this.reportName.substring(0, 31)}</x:Name>
                                    <x:WorksheetOptions>
                                        <x:DisplayGridlines/>
                                    </x:WorksheetOptions>
                                </x:ExcelWorksheet>
                            </x:ExcelWorksheets>
                        </x:ExcelWorkbook>
                    </xml>
                    <![endif]-->
                    <meta charset="utf-8">
                    <title>${this.reportName}</title>
                </head>
                <body>
                    <h2 style="font-family: sans-serif; color: #0f172a; margin-bottom: 15px;">${this.reportName}</h2>
                    <table style="border-collapse: collapse; width: 100%;">
                        <thead>
                            <tr>${headers}</tr>
                        </thead>
                        <tbody>
                            ${rowsHtml}
                        </tbody>
                    </table>
                </body>
                </html>
            `;

            const base64Content = btoa(unescape(encodeURIComponent(htmlContent)));
            const dataUri = `data:application/vnd.ms-excel;base64,${base64Content}`;
            
            const link = document.createElement('a');
            link.setAttribute('href', dataUri);
            link.setAttribute('download', `${this.reportName}.xls`);
            link.style.visibility = 'hidden';
            
            const container = this.template.querySelector('.report-view-wrapper');
            if (container) {
                container.appendChild(link);
                link.click();
                container.removeChild(link);
            } else {
                link.click();
            }
            
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `Report "${this.reportName}" exported successfully as Excel.`,
                variant: 'success'
            }));
        } catch (e) {
            console.error('Error exporting Excel:', e);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Failed to export report to Excel.',
                variant: 'error'
            }));
        }
    }

    handleExportPdf() {
        try {
            const headers = this.columns.map(c => `<th style="background-color: #0f172a; color: #ffffff; font-weight: bold; border: 1px solid #cbd5e1; padding: 8px; text-align: left;">${c.label}</th>`).join('');
            
            let rowsHtml = '';
            const dataToExport = this.groupedReportData || [];
            
            dataToExport.forEach(group => {
                rowsHtml += `<tr style="background-color: #f1f5f9; font-weight: bold;"><td colspan="${this.columns.length}" style="border: 1px solid #cbd5e1; padding: 8px;">${group.displayName}</td></tr>`;
                const rows = group.rows || [];
                rows.forEach(row => {
                    let rowHtml = '<tr>';
                    row.cells.forEach(cell => {
                        let val = cell.value !== undefined && cell.value !== null ? String(cell.value) : '';
                        if (cell.isBoolean) {
                            val = cell.booleanValue ? 'True' : 'False';
                        }
                        rowHtml += `<td style="border: 1px solid #cbd5e1; padding: 8px;">${val}</td>`;
                    });
                    rowHtml += '</tr>';
                    rowsHtml += rowHtml;
                });
                
                if (group.isSubtotalVisible) {
                    rowsHtml += `<tr style="background-color: #f8fafc; font-weight: bold;"><td colspan="${this.columns.length}" style="border: 1px solid #cbd5e1; padding: 8px;">Subtotal: ${group.count} records</td></tr>`;
                }
            });

            if (this.showGrandTotal) {
                rowsHtml += `<tr style="background-color: #e2e8f0; font-weight: bold;"><td colspan="${this.columns.length}" style="border: 1px solid #cbd5e1; padding: 8px;">Grand Total: ${this.totalRowCount} records</td></tr>`;
            }

            const htmlContent = `
                <html>
                <head>
                    <title>${this.reportName}</title>
                    <style>
                        @page {
                            size: landscape;
                            margin: 15mm;
                        }
                        body {
                            font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                            color: #0f172a;
                            padding: 10px;
                        }
                        .header {
                            margin-bottom: 25px;
                            border-bottom: 2px solid #cbd5e1;
                            padding-bottom: 12px;
                        }
                        .title {
                            font-size: 24px;
                            font-weight: bold;
                            color: #0f172a;
                            margin: 0;
                        }
                        .subtitle {
                            font-size: 13px;
                            color: #64748b;
                            margin-top: 6px;
                        }
                        table {
                            width: 100%;
                            border-collapse: collapse;
                            margin-top: 15px;
                        }
                        tr {
                            page-break-inside: avoid;
                        }
                        th, td {
                            border: 1px solid #cbd5e1;
                            text-align: left;
                            padding: 8px 10px;
                            font-size: 11px;
                        }
                        th {
                            background-color: #0f172a;
                            color: white;
                            font-weight: bold;
                        }
                    </style>
                </head>
                <body>
                    <div class="header">
                        <div class="title">${this.reportName}</div>
                        <div class="subtitle">Report Type: ${this.reportType} | Export Date: ${new Date().toLocaleDateString()}</div>
                    </div>
                    <table>
                        <thead>
                            <tr>${headers}</tr>
                        </thead>
                        <tbody>
                            ${rowsHtml}
                        </tbody>
                    </table>
                    <script>
                        window.onload = function() {
                            window.print();
                            setTimeout(function() { window.close(); }, 1000);
                        };
                    <\/script>
                </body>
                </html>
            `;

            const printWindow = window.open('', '_blank');
            if (printWindow) {
                printWindow.document.open();
                printWindow.document.write(htmlContent);
                printWindow.document.close();
                
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: `Report "${this.reportName}" prepared for PDF download.`,
                    variant: 'success'
                }));
            } else {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Popup Blocked',
                    message: 'Please allow popups to export the PDF.',
                    variant: 'warning'
                }));
            }
        } catch (e) {
            console.error('Error exporting PDF:', e);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Failed to export report to PDF.',
                variant: 'error'
            }));
        }
    }

    handleExportDoc() {
        try {
            const headers = this.columns.map(c => `<th style="background-color: #f2f2f2; border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 11pt; text-align: left;">${c.label}</th>`).join('');
            
            let rowsHtml = '';
            const dataToExport = this.groupedReportData || [];
            
            dataToExport.forEach(group => {
                rowsHtml += `<tr><td colspan="${this.columns.length}" style="font-weight: bold; background-color: #f1f5f9; border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 11pt; text-align: left;">${group.displayName}</td></tr>`;
                const rows = group.rows || [];
                rows.forEach(row => {
                    let rowHtml = '<tr>';
                    row.cells.forEach(cell => {
                        let val = cell.value !== undefined && cell.value !== null ? String(cell.value) : '';
                        if (cell.isBoolean) {
                            val = cell.booleanValue ? 'True' : 'False';
                        }
                        rowHtml += `<td style="border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 10pt; text-align: left;">${val}</td>`;
                    });
                    rowHtml += '</tr>';
                    rowsHtml += rowHtml;
                });
                
                if (group.isSubtotalVisible) {
                    rowsHtml += `<tr><td colspan="${this.columns.length}" style="font-weight: bold; background-color: #f8fafc; border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 10pt; text-align: left;">Subtotal: ${group.count} records</td></tr>`;
                }
            });

            if (this.showGrandTotal) {
                rowsHtml += `<tr><td colspan="${this.columns.length}" style="font-weight: bold; background-color: #e2e8f0; border: 1px solid #cbd5e1; padding: 8px; font-family: sans-serif; font-size: 11pt; text-align: left;">Grand Total: ${this.totalRowCount} records</td></tr>`;
            }

            const htmlContent = `
                <html xmlns:o="urn:schemas-microsoft-com:office:office" xmlns:w="urn:schemas-microsoft-com:office:word" xmlns="http://www.w3.org/TR/REC-html40">
                <head>
                    <meta charset="utf-8">
                    <title>${this.reportName}</title>
                    <style>
                        @page Section1 {
                            size: 11.0in 8.5in; /* Landscape */
                            margin: 1.0in 1.0in 1.0in 1.0in;
                            mso-header-margin: .5in;
                            mso-footer-margin: .5in;
                            mso-paper-source: 0;
                        }
                        div.Section1 {
                            page: Section1;
                        }
                        table { border-collapse: collapse; width: 100%; }
                        th, td { border: 1px solid #cbd5e1; text-align: left; padding: 8px; font-family: Arial, sans-serif; }
                        th { background-color: #f2f2f2; font-weight: bold; }
                    </style>
                </head>
                <body>
                    <div class="Section1">
                    <h2>${this.reportName}</h2>
                    <table>
                        <thead>
                            <tr>${headers}</tr>
                        </thead>
                        <tbody>
                            ${rowsHtml}
                        </tbody>
                    </table>
                    </div>
                </body>
                </html>
            `;

            const base64Content = btoa(unescape(encodeURIComponent(htmlContent)));
            const dataUri = `data:application/msword;base64,${base64Content}`;
            
            const link = document.createElement('a');
            link.setAttribute('href', dataUri);
            link.setAttribute('download', `${this.reportName}.doc`);
            link.style.visibility = 'hidden';
            
            const container = this.template.querySelector('.report-view-wrapper');
            if (container) {
                container.appendChild(link);
                link.click();
                container.removeChild(link);
            } else {
                link.click();
            }
            
            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `Report "${this.reportName}" exported successfully as DOC.`,
                variant: 'success'
            }));
        } catch (e) {
            console.error('Error exporting DOC:', e);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Failed to export report to DOC.',
                variant: 'error'
            }));
        }
    }

    handleActionSelect(event) {
        const actionValue = event.detail.value;
        if (actionValue === 'export') {
            this.handleExport();
        } else if (actionValue === 'refresh') {
            this.handleRefresh();
        } else {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Action Triggered',
                message: `The action "${actionValue.toUpperCase()}" was triggered for report "${this.reportName}".`,
                variant: 'info'
            }));
        }
    }

    connectedCallback() {
        this.processReportData();
    }

    processReportData() {
        let rawData = [];
        if (this.reportType === 'Licenses') {
            rawData = (this.licenseData && this.licenseData.data && this.licenseData.data.length > 0) 
                ? this.licenseData.data 
                : (this.reportId === 'mock-3' ? this.getMockLicensesFallback() : []);

            if (this.priorityValue && this.priorityValue !== 'All Priority') {
                rawData = rawData.filter(r => r.priorityLevel === this.priorityValue);
            }
        } else if (this.reportType === 'Devices') {
            rawData = (this.deviceData && this.deviceData.data && this.deviceData.data.length > 0)
                ? this.deviceData.data.slice() // clone
                : (this.reportId === 'mock-5' ? this.getMockDevicesFallback() : []);

            // Apply device filter if selected (All / Active / Unassigned)
            if (this.selectedFilter && this.selectedFilter !== 'All') {
                if (this.selectedFilter === 'Unassigned') {
                    rawData = rawData.filter(r => (r.assignedTo && String(r.assignedTo).toLowerCase() === 'unassigned'));
                } else if (this.selectedFilter === 'Active') {
                    rawData = rawData.filter(r => !(r.assignedTo && String(r.assignedTo).toLowerCase() === 'unassigned'));
                }
            }
        } else if (this.reportType === 'Tickets by Customer') {
            this.showTicketReport = true;
        } 
        else {
            rawData = (this.caseData && this.caseData.data && this.caseData.data.length > 0)
                ? this.caseData.data
                : (this.reportId === 'mock-2' ? this.getMockCasesFallback() : []);
        }

        this.buildColumnsAndRows(rawData);
        this.initializeChart();
    }

    buildColumnsAndRows(rawData) {
        if (this.reportType === 'Licenses') {
            this.columns = [
                { label: 'License ID', fieldName: 'ascId' },
                { label: 'Customer Account', fieldName: 'customer' },
                { label: 'Server Name', fieldName: 'serverName' },
                { label: 'Expiry Date', fieldName: 'expiryDate' },
                { label: 'Days Left', fieldName: 'daysLeft' },
                { label: 'Priority Level', fieldName: 'priorityLevel' },
                { label: 'Featured', fieldName: 'isFeatured' }
            ];
            this.groupByField = 'priorityLevel';
            this.rawCases = rawData.map(row => {
                const uniqueId = row.id || row.ascId;
                const cells = [
                    { key: uniqueId + '-ascId', value: row.ascId, class: 'text-link' },
                    { key: uniqueId + '-customer', value: row.customer, class: 'text-link' },
                    { key: uniqueId + '-serverName', value: row.serverName, class: '' },
                    { key: uniqueId + '-expiryDate', value: row.expiryDate, class: '' },
                    { key: uniqueId + '-daysLeft', value: row.daysLeft, class: '' },
                    { key: uniqueId + '-priorityLevel', value: row.priorityLevel, class: '' },
                    { key: uniqueId + '-isFeatured', isBoolean: true, booleanValue: row.isFeatured, class: '' }
                ];
                cells.forEach(c => { c.isDash = c.value === '-'; });
                return {
                    id: uniqueId,
                    status: row.priorityLevel,
                    isSelected: false,
                    ...row,
                    cells: cells
                };
            });
        } else if (this.reportType === 'Devices') {
            this.columns = [
                { label: 'Serial Number', fieldName: 'serial' },
                { label: 'Device Type', fieldName: 'type' },
                { label: 'Assigned To', fieldName: 'assignedTo' },
                { label: 'Ship Date', fieldName: 'shipDate' },
                { label: 'Warranty Expiry', fieldName: 'warrantyDate' }
            ];
            this.groupByField = 'assignedTo';
            this.rawCases = rawData.map(row => {
                const uniqueId = row.id || row.serial;
                const cells = [
                    { key: uniqueId + '-serial', value: row.serial, class: 'text-link' },
                    { key: uniqueId + '-type', value: row.type, class: '' },
                    { key: uniqueId + '-assignedTo', value: row.assignedTo, class: 'text-link' },
                    { key: uniqueId + '-shipDate', value: row.shipDate, class: '' },
                    { key: uniqueId + '-warrantyDate', value: row.warrantyDate, class: '' }
                ];
                cells.forEach(c => { c.isDash = c.value === '-'; });
                return {
                    id: uniqueId,
                    status: row.assignedTo,
                    isSelected: false,
                    ...row,
                    cells: cells
                };
            });
        } else {
            this.columns = [
                { label: 'Status', fieldName: 'status' },
                { label: 'Case Last Modified By', fieldName: 'modifiedBy' },
                { label: 'Account Name', fieldName: 'account' },
                { label: 'Subject', fieldName: 'subject' },
                { label: 'Date/Time Opened', fieldName: 'dateOpened' },
                { label: 'Age (Days)', fieldName: 'age' },
                { label: 'Open', fieldName: 'isOpen' },
                { label: 'Closed', fieldName: 'isClosed' },
                { label: 'Type', fieldName: 'type' },
                { label: 'Description', fieldName: 'description' }
            ];
            this.groupByField = 'status';
            this.rawCases = rawData.map(row => {
                const uniqueId = row.id || row.caseNumber;
                const cells = [
                    { key: uniqueId + '-status', value: row.status, class: '' },
                    { key: uniqueId + '-modifiedBy', value: row.modifiedBy, class: 'text-link' },
                    { key: uniqueId + '-account', value: row.account, class: 'text-link' },
                    { key: uniqueId + '-subject', value: row.subject, class: 'text-link' },
                    { key: uniqueId + '-dateOpened', value: row.dateOpened, class: '' },
                    { key: uniqueId + '-age', value: row.age, class: '' },
                    { key: uniqueId + '-isOpen', isBoolean: true, booleanValue: row.isOpen, class: '' },
                    { key: uniqueId + '-isClosed', isBoolean: true, booleanValue: !row.isOpen, class: '' },
                    { key: uniqueId + '-type', value: row.type, class: '' },
                    { key: uniqueId + '-description', value: row.description, class: '' }
                ];
                cells.forEach(c => { c.isDash = c.value === '-'; });
                return {
                    id: uniqueId,
                    status: row.status,
                    isSelected: false,
                    ...row,
                    cells: cells
                };
            });
        }
    }

    // Toggle Handlers
    handleRowCountsToggle(event) {
        this.showRowCounts = event.target.checked;
    }

    handleDetailRowsToggle(event) {
        this.showDetailRows = event.target.checked;
    }

    handleSubtotalsToggle(event) {
        this.showSubtotals = event.target.checked;
    }

    handleGrandTotalToggle(event) {
        this.showGrandTotal = event.target.checked;
    }

    // Checkbox Handlers
    get isAllSelected() {
        return this.rawCases.length > 0 && this.rawCases.every(row => row.isSelected);
    }

    handleSelectAll(event) {
        const isChecked = event.target.checked;
        this.rawCases = this.rawCases.map(row => {
            return { ...row, isSelected: isChecked };
        });
    }

    handleRowSelect(event) {
        const rowId = event.target.dataset.id;
        const isChecked = event.target.checked;
        this.rawCases = this.rawCases.map(row => {
            if (row.id === rowId) {
                return { ...row, isSelected: isChecked };
            }
            return row;
        });
    }

    // Column Sorting
    get columnsWithSort() {
        return this.columns.map(col => {
            let iconName = 'utility:chevrondown';
            let iconClass = 'sort-icon muted slds-m-left_xx-small';
            if (this.sortField === col.fieldName) {
                iconName = this.sortDirection === 'asc' ? 'utility:arrowup' : 'utility:arrowdown';
                iconClass = 'sort-icon active slds-m-left_xx-small';
            }
            return {
                ...col,
                sortIcon: iconName,
                sortIconClass: iconClass
            };
        });
    }

    handleSort(event) {
        const field = event.currentTarget.dataset.field;
        if (!field) return;

        if (this.sortField === field) {
            this.sortDirection = this.sortDirection === 'asc' ? 'desc' : 'asc';
        } else {
            this.sortField = field;
            this.sortDirection = 'asc';
        }
        this.sortData();
    }

    sortData() {
        const field = this.sortField;
        const direction = this.sortDirection;
        const isAsc = direction === 'asc';

        this.rawCases = [...this.rawCases].sort((a, b) => {
            let valA = a[field];
            let valB = b[field];

            if (valA === undefined || valA === null) valA = '';
            if (valB === undefined || valB === null) valB = '';

            if (typeof valA === 'string') valA = valA.toLowerCase();
            if (typeof valB === 'string') valB = valB.toLowerCase();

            if (!isNaN(Number(valA)) && !isNaN(Number(valB)) && valA !== '' && valB !== '') {
                valA = Number(valA);
                valB = Number(valB);
            }

            if (valA < valB) return isAsc ? -1 : 1;
            if (valA > valB) return isAsc ? 1 : -1;
            return 0;
        });
    }

    // Group Collapse / Expand
    toggleGroupCollapse(event) {
        const status = event.currentTarget.dataset.status;
        if (status) {
            this.collapsedGroups = {
                ...this.collapsedGroups,
                [status]: !this.collapsedGroups[status]
            };
        }
    }

    // Cell Link Navigation click mock
    handleCellClick(event) {
        const isLink = event.target.dataset.class === 'text-link';
        const val = event.target.dataset.value;
        if (isLink) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Navigation',
                message: `Navigating to detail record for "${val}"...`,
                variant: 'info'
            }));
        }
    }

    // Compute Groups dynamically
    get groupedReportData() {
        const groupsMap = {};
        
        this.rawCases.forEach(c => {
            const status = c.status || 'Other';
            if (!groupsMap[status]) {
                groupsMap[status] = {
                    status: status,
                    count: 0,
                    rows: []
                };
            }
            groupsMap[status].count++;
            groupsMap[status].rows.push(c);
        });

        const order = { 'New': 1, 'Working': 2, 'Escalated': 3, 'Critical': 1, 'Medium': 2, 'Standard': 3 };
        const groupsArray = Object.values(groupsMap).sort((a, b) => {
            const orderA = order[a.status] || 99;
            const orderB = order[b.status] || 99;
            return orderA - orderB;
        });

        return groupsArray.map((group, index) => {
            const displayName = this.showRowCounts 
                ? `${group.status} (${group.count})` 
                : group.status;
            const isCollapsed = this.collapsedGroups[group.status] === true;
            return {
                ...group,
                id: `group-${index}`,
                displayName: displayName,
                isCollapsed: isCollapsed,
                chevronIcon: isCollapsed ? 'utility:chevronright' : 'utility:chevrondown',
                isRowsVisible: this.showDetailRows && !isCollapsed,
                isSubtotalVisible: this.showSubtotals && !isCollapsed
            };
        });
    }

    get totalRowCount() {
        return this.rawCases.length;
    }

    get isChartAvailable() {
        return this.showChart && this.rawCases && this.rawCases.length > 0;
    }

    get colspanCount() {
        return this.columns ? this.columns.length + 1 : 11;
    }

    get subtotalColspan() {
        return this.columns ? this.columns.length : 10;
    }

    renderedCallback() {
        if (this.chartjsLoaded) {
            this.initializeChart();
            return;
        }

        loadScript(this, chartjs)
            .then(() => {
                this.chartjsLoaded = true;
                this.initializeChart();
            })
            .catch(error => {
                console.error('Error loading Chart.js:', error);
            });
    }

    initializeChart() {
        setTimeout(() => {
            const canvas = this.template.querySelector('.report-chart-canvas');
            if (!canvas) {
                return;
            }

            if (this.chartInstance) {
                this.chartInstance.destroy();
                this.chartInstance = null;
            }

            const ctx = canvas.getContext('2d');
            
            const groupsMap = {};
            this.rawCases.forEach(c => {
                const groupVal = c.status || 'Other';
                if (!groupsMap[groupVal]) {
                    groupsMap[groupVal] = 0;
                }
                groupsMap[groupVal]++;
            });
            
            let labels = [];
            if (this.reportType === 'Licenses') {
                labels = ['Critical', 'Medium', 'Standard'];
            } else if (this.reportType === 'Devices') {
                labels = ['ACM Partner', 'Unassigned'];
            } else {
                labels = ['New', 'Working', 'Escalated'];
            }
            
            // Append any other status groups found
            Object.keys(groupsMap).forEach(key => {
                if (!labels.includes(key)) {
                    labels.push(key);
                }
            });

            const data = labels.map(lbl => groupsMap[lbl] || 0);

            this.chartInstance = new window.Chart(ctx, {
                type: 'bar',
                data: {
                    labels: labels,
                    datasets: [{
                        label: this.reportType,
                        data: data,
                        backgroundColor: '#3b82f6',
                        barThickness: 50,
                        maxBarThickness: 70
                    }]
                },
                options: {
                    responsive: true,
                    maintainAspectRatio: false,
                    legend: {
                        display: false
                    },
                    scales: {
                        xAxes: [{
                            gridLines: {
                                display: false
                            },
                            ticks: {
                                fontColor: '#475569',
                                fontFamily: "'Outfit', 'Inter', sans-serif",
                                fontSize: 12,
                                fontStyle: '600'
                            }
                        }],
                        yAxes: [{
                            gridLines: {
                                color: '#f1f5f9',
                                drawBorder: false
                            },
                            ticks: {
                                beginAtZero: true,
                                stepSize: 2,
                                fontColor: '#94a3b8',
                                fontFamily: "'Outfit', 'Inter', sans-serif",
                                fontSize: 11
                            }
                        }]
                    },
                    tooltips: {
                        backgroundColor: 'rgba(17, 24, 39, 0.9)',
                        titleFontFamily: "'Outfit', 'Inter', sans-serif",
                        bodyFontFamily: "'Outfit', 'Inter', sans-serif",
                        cornerRadius: 6,
                        xPadding: 10,
                        yPadding: 10
                    }
                }
            });
        }, 50);
    }

    getMockCasesFallback() {
        return [
            { id: 'c-1', modifiedBy: 'A & Z Enterprise', account: 'Cosmos Ltd', subject: '-', status: 'New', dateOpened: '2/16/2026, 9:33 PM', age: 1927, type: 'Mechanical', isOpen: true },
            { id: 'c-2', modifiedBy: 'A & Z Enterprise', account: 'Cosmos Ltd', subject: 'Solar Panel Warranty', status: 'New', dateOpened: '2/16/2026, 9:39 PM', age: 1927, type: 'Structural', isOpen: true },
            { id: 'c-3', modifiedBy: 'A & Z Enterprise', account: 'Cosmos Ltd', subject: '-', status: 'New', dateOpened: '2/17/2026, 9:43 PM', age: 1903, type: 'Structural', isOpen: true },
            { id: 'c-4', modifiedBy: 'A & Z Enterprise', account: 'Cosmos Ltd', subject: '-', status: 'New', dateOpened: '2/17/2026, 9:31 PM', age: 1903, type: 'Electronic', isOpen: true },
            { id: 'c-5', modifiedBy: 'A & Z Enterprise', account: 'FDC Inc', subject: '-', status: 'New', dateOpened: '2/17/2026, 3:08 AM', age: 1922, type: 'Electronic', isOpen: true },
            { id: 'c-6', modifiedBy: 'A & Z Enterprise', account: 'A & Z Enterprise', subject: 'Feature enhancement request: biometric logs', status: 'New', dateOpened: '2/11/2026, 2:30 AM', age: 2066, type: 'Electronic', isOpen: true },
            
            { id: 'c-7', modifiedBy: 'User1770705652327505272', account: 'Test_ABC_INC', subject: 'My Device is not Working', status: 'Working', dateOpened: '2/11/2026, 3:12 AM', age: 2066, type: '-', isOpen: true },
            { id: 'c-8', modifiedBy: 'User1770705652327505272', account: 'FDC Inc', subject: 'My Device is not Working', status: 'Working', dateOpened: '2/11/2026, 2:46 AM', age: 2066, type: '-', isOpen: true },
            { id: 'c-9', modifiedBy: 'User1770705652327505272', account: 'A & Z Enterprise', subject: 'Device is not working', status: 'Working', dateOpened: '2/13/2026, 2:01 AM', age: 2019, type: '-', isOpen: true },
            { id: 'c-10', modifiedBy: 'A & Z Enterprise', account: 'A & Z Enterprise', subject: 'Access Control API not responding', status: 'Working', dateOpened: '2/11/2026, 2:28 AM', age: 2066, type: 'Electrical', isOpen: true },
            
            { id: 'c-11', modifiedBy: 'A & Z Enterprise', account: 'Cosmos Ltd', subject: 'Severe network disconnect on IXM device', status: 'Escalated', dateOpened: '2/15/2026, 8:40 AM', age: 1910, type: 'Structural', isOpen: true },
            { id: 'c-12', modifiedBy: 'A & Z Enterprise', account: 'FDC Inc', subject: 'High temperature warning alerts', status: 'Escalated', dateOpened: '2/16/2026, 1:15 PM', age: 1905, type: 'Mechanical', isOpen: true }
        ];
    }

    getMockDevicesFallback() {
        return [
            { id: 'dev-1', serial: 'SRI50QDXNW', type: 'TITAN FV5 Test', assignedTo: 'ACM Partner', shipDate: '2024-12-31', warrantyDate: '2026-12-31' },
            { id: 'dev-2', serial: 'KTORB9YQWV', type: 'TOUCH3 tEST', assignedTo: 'ACM Partner', shipDate: '2024-12-31', warrantyDate: '2026-12-31' },
            { id: 'dev-3', serial: 'SRI50QDXN1', type: 'TITAN FV5 Test', assignedTo: 'Unassigned', shipDate: '2025-01-15', warrantyDate: '2027-01-15' },
            { id: 'dev-4', serial: 'KTORB9YQW2', type: 'TOUCH3 tEST', assignedTo: 'Unassigned', shipDate: '2025-01-20', warrantyDate: '2027-01-20' }
        ];
    }

    getMockLicensesFallback() {
        return [
            { id: 'lic-1', ascId: 'LIC-1001', customer: 'ACM Partner', serverName: 'Digital Prod Server', expiryDate: '2026-06-02', daysLeft: 1, priorityLevel: 'Critical', isFeatured: true },
            { id: 'lic-2', ascId: 'LIC-1004', customer: 'ACM Partner', serverName: 'Digital Prod Server 1', expiryDate: '2026-05-28', daysLeft: 0, priorityLevel: 'Critical', isFeatured: false },
            { id: 'lic-3', ascId: 'LIC-1002', customer: 'FDC Inc', serverName: 'SERVER-019', expiryDate: '2026-07-15', daysLeft: 44, priorityLevel: 'Standard', isFeatured: true },
            { id: 'lic-4', ascId: 'LIC-1003', customer: 'Cosmos Ltd', serverName: 'SERVER-022', expiryDate: '2026-06-25', daysLeft: 24, priorityLevel: 'Medium', isFeatured: false }
        ];
    }
}