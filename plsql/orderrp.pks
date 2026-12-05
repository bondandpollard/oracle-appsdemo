CREATE OR REPLACE PACKAGE orderrp AS
  /*
  ** (c) Bond and Pollard Ltd 2022
  ** This software is free to use and modify at your own risk.
  ** 
  ** Module Name   : orderrp
  ** Description   : Order Rules Package
  ** 
  **------------------------------------------------------------------------
  ** Modification History
  **  
  ** Date            Name                 Description
  **------------------------------------------------------------------------
  ** 05/08/2022     Ian Bond              Program created
  ** 23/04/2026     Ian Bond              Comment added as test
  ** 05/12/2026     Ian Bond              Clarify price selection and return values.
  ** 05/12/2026     Ian Bond              Fix PRICEONDATE for open-ended future prices.
  **   
  */


  /*
  ** Global constants
  */


  /*
  ** Global variables
  */


  /*
  ** Global exceptions
  */



  /*
  ** Public functions and procedures
  */

  /*
  ** currentprice - return the current price of a product
  **
  ** Returns the highest STDPRICE effective at SYSDATE.
  ** A NULL ENDDATE is treated as SYSDATE.
  **
  ** IN
  **   p_prodid         - Product ID
  ** RETURN
  **   NUMBER the current standard price, or 0 if no applicable price is found
  **   or an exception occurs.
  ** EXCEPTIONS
  **   Exceptions are handled internally; returns 0.
  */
  FUNCTION currentprice ( 
    p_prodid IN NUMBER
  ) RETURN NUMBER;

  /*
  ** priceondate - return the product price effective at specified date
  **
  ** Returns the highest STDPRICE effective at the specified date.
  ** A NULL ENDDATE indicates an open-ended price, including for future dates.
  **
  ** IN
  **   p_prodid         - Product ID
  **   p_date           - Effective date of product price; defaults to SYSDATE
  **                      when omitted or NULL
  ** RETURN
  **   NUMBER the standard price, or 0 if no applicable price is found
  **   or an exception occurs.
  ** EXCEPTIONS
  **   Exceptions are handled internally; returns 0.
  */
  FUNCTION priceondate ( 
    p_prodid IN NUMBER,
    p_date   IN DATE DEFAULT SYSDATE
  ) RETURN NUMBER;
  
  /*
  ** minprice - return the minimum price of a product
  **
  ** Returns the highest MINPRICE effective at SYSDATE.
  ** A NULL ENDDATE is treated as SYSDATE.
  **
  ** IN
  **   p_prodid         - Product ID
  ** RETURN
  **   NUMBER the applicable minimum price, or 0 if no applicable price is found
  **   or an exception occurs.
  ** EXCEPTIONS
  **   Exceptions are handled internally; returns 0.
  */
  FUNCTION minprice ( 
    p_prodid IN NUMBER
  ) RETURN NUMBER;


END orderrp;
/
