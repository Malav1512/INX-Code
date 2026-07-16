import { LightningElement, wire, api } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import { refreshApex } from '@salesforce/apex';
import chartjs from '@salesforce/resourceUrl/CustomerChartJS';
import getCustomerTicketReport from '@salesforce/apex/CustomerTicketReportController.getCustomerTicketReport';

const columns = [
    { label: 'Customer', fieldName: 'customer', type: 'text' },
    { label: 'Total', fieldName: 'total', type: 'number' },
    { label: 'Open', fieldName: 'open', type: 'number' },
    { label: 'New', fieldName: 'newcase', type: 'number' },
    { label: 'Pending', fieldName: 'pending', type: 'number' },
    { label: 'Resolved', fieldName: 'resolved', type: 'number' },
    { label: 'Closed', fieldName: 'closed', type: 'number' },
    { label: 'Resolution %', fieldName: 'resolution', type: 'percent' }
];

export default class CustomerTicketReport extends LightningElement {
    @api statusFilter;
    @api priorityFilter;
    columns = columns;
    data = [];
    allData = [];
    searchTerm = '';
    wiredResult;
    error;
    barChart;
    hasChartData = false;
    isLoading = true;
    isChartScriptLoaded = false;
    sortField = '';
    sortDirection = '';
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
        const fieldName = event.currentTarget.dataset.field;
        if (!fieldName) {
            return;
        }

        if (this.sortField === fieldName) {
            this.sortDirection = this.sortDirection === 'asc' ? 'desc' : 'asc';
        } else {
            this.sortField = fieldName;
            this.sortDirection = 'asc';
        }

        this.sortData();
    }

    sortData() {
        if (!Array.isArray(this.data)) {
            return;
        }

        const direction = this.sortDirection === 'asc' ? 1 : -1;
        this.data = [...this.data].sort((a, b) => {
            const aValue = a[this.sortField];
            const bValue = b[this.sortField];

            if (aValue === bValue) {
                return 0;
            }
            if (aValue == null) {
                return 1 * direction;
            }
            if (bValue == null) {
                return -1 * direction;
            }

            if (typeof aValue === 'string' || typeof bValue === 'string') {
                return aValue.toString().localeCompare(bValue.toString(), undefined, { numeric: true }) * direction;
            }

            return (aValue > bValue ? 1 : -1) * direction;
        });
    }

    renderedCallback() {
        if (!this.isChartScriptLoaded) {
            loadScript(this, chartjs)
                .then(() => {
                    this.isChartScriptLoaded = true;
                    this.recreateBarChart();
                })
                .catch(error => {
                    console.error('Failed to load Chart.js:', error);
                    this.error = error;
                });
        } else {
            this.recreateBarChart();
        }
    }

    recreateBarChart() {
        if (this.hasChartData && window.Chart) {
            const canvas = this.template.querySelector('.bar-chart-canvas');
            if (canvas && !this.barChart) {
                this.createBarChart();
            }
        }
    }

    @wire(getCustomerTicketReport, { statusFilter: '$statusFilter', priorityFilter: '$priorityFilter' })
    wiredReport(result) {
        this.wiredResult = result;
        const { data, error } = result;
        if (data) {
            this.allData = data;
            this.error = undefined;
            this.filterAndProcessData();
            this.isLoading = false;
            console.log('Fetched customer ticket report data:', data);
        } else if (error) {
            this.allData = [];
            this.data = [];
            this.hasChartData = false;
            this.isLoading = false;
            console.error('Error fetching customer ticket report:', error);
            this.error = error;
        }
    }

    @api
    loadReportData(searchTerm) {
        this.searchTerm = searchTerm || '';
        this.filterAndProcessData();
    }

    filterAndProcessData() {
        if (!this.allData) {
            this.data = [];
            this.hasChartData = false;
            return;
        }
        
        let filtered = [...this.allData];
        if (this.searchTerm && this.searchTerm.trim() !== '') {
            const term = this.searchTerm.toLowerCase();
            filtered = filtered.filter(item => 
                item.customer && item.customer.toLowerCase().includes(term)
            );
        }
        this.data = filtered;
        this.hasChartData = Array.isArray(filtered) && filtered.length > 0;
        
        setTimeout(() => {
            this.createBarChart();
        }, 50);
    }

    @api
    refreshReport() {
        this.isLoading = true;
        return refreshApex(this.wiredResult)
            .then(() => {
                this.isLoading = false;
            })
            .catch(error => {
                this.isLoading = false;
                this.error = error;
            });
    }

    createBarChart() {
        if (!this.hasChartData || !window.Chart) {
            return;
        }
        console.log('createBarChart : 1');
        const topAccounts = [...this.data]
            .sort((a, b) => b.total - a.total)
            .slice(0, 10);

        const customers = [];
        const newCases = [];
        const openCases = [];
        const pendingCases = [];
        const resolvedCases = [];
        const closedCases = [];

        topAccounts.forEach(account => {
            customers.push(account.customer);
            newCases.push(account.newcase || 0);
            openCases.push(account.open || 0);
            pendingCases.push(account.pending || 0);
            resolvedCases.push(account.resolved || 0);
            closedCases.push(account.closed || 0);
        });
        const canvas = this.template.querySelector('.bar-chart-canvas');
        if (!canvas) {
            return;
        }

        const ctx = canvas.getContext('2d');
        if (!ctx) {
            return;
        }
        console.log('createBarChart : 2');
        if (this.barChart) {
            this.barChart.destroy();
        }
        console.log('createBarChart : 1');
        const datasets = [
                    {
                        label: 'New',
                        data: newCases,
                        borderWidth: 1,
                        borderColor:'#eab30b',
                        backgroundColor: '#eab30b',
                        maxBarThickness: 40, 
                    },
                    {
                        label: 'Open',
                        data: openCases,
                        borderWidth: 1,
                        borderColor: '#eab308',
                        backgroundColor: '#eab308',
                        maxBarThickness: 40, 
                    },
                    {
                        label: 'Pending',
                        data: pendingCases,
                        borderWidth: 1,
                        borderColor: '#3b82f6',
                        backgroundColor: '#3b82f6',
                        maxBarThickness: 40, 
                    },
                    {
                        label: 'Resolved',
                        data: resolvedCases,
                        borderWidth: 1,
                        borderColor: '#22c55e',
                        backgroundColor: '#22c55e',
                        maxBarThickness: 40, 
                    },
                    {
                        label: 'Closed',
                        data: closedCases,
                        borderWidth: 1,
                        borderColor: '#64748b',
                        backgroundColor: '#64748b',
                        maxBarThickness: 40, 
                    }
                ];
                console.log('Datasets:', datasets);
        this.barChart = new window.Chart(ctx, {
            type: 'bar',
            data: {
                labels: customers,
                datasets: datasets            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: {
                    legend: {
                        position: 'top',
                        labels: {
                            usePointStyle: true,
                            pointStyle: 'rect', // square
                            boxWidth: 12,
                            boxHeight: 12
                        }
                    },
                    title: {
                        display: true,
                        text: 'Top 10 Accounts by Case Count'
                    }
                },
                scales: {
                    x: {
                        stacked: true
                    },
                    y: {
                        stacked: true,
                        beginAtZero: true,
                        title: {
                            display: true,
                            text: 'Cases'
                        }
                    }
                }
            }
        });
    }
}